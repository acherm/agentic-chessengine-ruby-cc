# frozen_string_literal: true

module ChessEngine
  module Evaluation
    TEMPO_BONUS = 12

    DOUBLED_PAWN_PENALTY   = -10
    ISOLATED_PAWN_PENALTY  = -20
    PASSED_PAWN_BONUS      = [0, 10, 20, 40, 60, 100, 150, 0].freeze
    CONNECTED_PASSER_BONUS = [0, 5, 10, 20, 35, 60, 90, 0].freeze
    BISHOP_PAIR_BONUS      = 30
    ROOK_OPEN_FILE_BONUS   = 25
    ROOK_SEMI_OPEN_BONUS   = 12
    ROOK_SEVENTH_BONUS     = 20
    PAWN_SHIELD_BONUS      = 10
    KING_OPEN_FILE_PENALTY = -25
    KNIGHT_OUTPOST_BONUS   = 15
    KNIGHT_OUTPOST_SUPPORTED = 10

    # Mobility bonuses (centipawns per safe square)
    KNIGHT_MOBILITY = 4
    BISHOP_MOBILITY = 5
    ROOK_MOBILITY   = 3
    QUEEN_MOBILITY  = 1

    # King tropism: bonus for pieces being close to enemy king
    KING_TROPISM = [0, 0, 3, 2, 2, 1, 0].freeze  # indexed by piece type, per proximity unit

    module_function

    def evaluate(board)
      # Tapered material + PST from incremental tracking (very fast)
      score = board.tapered_score

      squares = board.squares
      wpf = board.w_pawn_files
      bpf = board.b_pawn_files

      # Bishop pair
      score += BISHOP_PAIR_BONUS if board.w_bishops >= 2
      score -= BISHOP_PAIR_BONUS if board.b_bishops >= 2

      # Pawn structure (uses cached file counts)
      w_pawn_file_mask = 0
      b_pawn_file_mask = 0
      8.times do |f|
        wc = wpf[f]
        bc = bpf[f]
        if wc > 0
          w_pawn_file_mask |= (1 << f)
          score += DOUBLED_PAWN_PENALTY * (wc - 1) if wc > 1
        end
        if bc > 0
          b_pawn_file_mask |= (1 << f)
          score -= DOUBLED_PAWN_PENALTY * (bc - 1) if bc > 1
        end
      end

      # Isolated pawns
      8.times do |f|
        if wpf[f] > 0
          has_neighbor = (f > 0 && wpf[f - 1] > 0) || (f < 7 && wpf[f + 1] > 0)
          score += ISOLATED_PAWN_PENALTY * wpf[f] unless has_neighbor
        end
        if bpf[f] > 0
          has_neighbor = (f > 0 && bpf[f - 1] > 0) || (f < 7 && bpf[f + 1] > 0)
          score -= ISOLATED_PAWN_PENALTY * bpf[f] unless has_neighbor
        end
      end

      wk = board.king_sq[0]
      bk = board.king_sq[1]
      wkf = wk & 7; wkr = wk >> 4
      bkf = bk & 7; bkr = bk >> 4

      # Scan board for: passed pawns, rook placement, mobility, king tropism
      sq = 0
      while sq < 128
        if (sq & 8) != 0
          sq += 8; next
        end
        piece = squares[sq]
        if piece == EMPTY
          sq += 1; next
        end

        pt = piece & 7
        color = piece & 8

        if pt == PAWN
          f = sq & 7
          r = sq >> 4
          if color == 0 # WHITE
            # Passed pawn check
            passed = true
            cr = r + 1
            while cr <= 7
              base = cr << 4
              if f > 0 && squares[base | (f - 1)] == B_PAWN
                passed = false; break
              end
              if squares[base | f] == B_PAWN
                passed = false; break
              end
              if f < 7 && squares[base | (f + 1)] == B_PAWN
                passed = false; break
              end
              cr += 1
            end
            if passed
              score += PASSED_PAWN_BONUS[r]
              # Connected passer bonus: another friendly pawn on adjacent file at same or +/-1 rank
              if f > 0 && (squares[(r << 4) | (f - 1)] == W_PAWN ||
                          (r > 0 && squares[((r - 1) << 4) | (f - 1)] == W_PAWN))
                score += CONNECTED_PASSER_BONUS[r]
              elsif f < 7 && (squares[(r << 4) | (f + 1)] == W_PAWN ||
                             (r > 0 && squares[((r - 1) << 4) | (f + 1)] == W_PAWN))
                score += CONNECTED_PASSER_BONUS[r]
              end
            end
          else # BLACK
            passed = true
            cr = r - 1
            while cr >= 0
              base = cr << 4
              if f > 0 && squares[base | (f - 1)] == W_PAWN
                passed = false; break
              end
              if squares[base | f] == W_PAWN
                passed = false; break
              end
              if f < 7 && squares[base | (f + 1)] == W_PAWN
                passed = false; break
              end
              cr -= 1
            end
            if passed
              score -= PASSED_PAWN_BONUS[7 - r]
              if f > 0 && (squares[(r << 4) | (f - 1)] == B_PAWN ||
                          (r < 7 && squares[((r + 1) << 4) | (f - 1)] == B_PAWN))
                score -= CONNECTED_PASSER_BONUS[7 - r]
              elsif f < 7 && (squares[(r << 4) | (f + 1)] == B_PAWN ||
                             (r < 7 && squares[((r + 1) << 4) | (f + 1)] == B_PAWN))
                score -= CONNECTED_PASSER_BONUS[7 - r]
              end
            end
          end

        elsif pt == KNIGHT
          f = sq & 7
          r = sq >> 4
          # Outpost evaluation
          if color == 0 # WHITE
            if r >= 3 && r <= 5
              no_enemy = (f == 0 || bpf[f - 1] == 0) && (f == 7 || bpf[f + 1] == 0)
              if no_enemy
                score += KNIGHT_OUTPOST_BONUS
                if (f > 0 && r > 0 && squares[((r - 1) << 4) | (f - 1)] == W_PAWN) ||
                   (f < 7 && r > 0 && squares[((r - 1) << 4) | (f + 1)] == W_PAWN)
                  score += KNIGHT_OUTPOST_SUPPORTED
                end
              end
            end
          else # BLACK
            if r >= 2 && r <= 4
              no_enemy = (f == 0 || wpf[f - 1] == 0) && (f == 7 || wpf[f + 1] == 0)
              if no_enemy
                score -= KNIGHT_OUTPOST_BONUS
                if (f > 0 && r < 7 && squares[((r + 1) << 4) | (f - 1)] == B_PAWN) ||
                   (f < 7 && r < 7 && squares[((r + 1) << 4) | (f + 1)] == B_PAWN)
                  score -= KNIGHT_OUTPOST_SUPPORTED
                end
              end
            end
          end
          # Mobility
          mob = 0
          KNIGHT_OFFSETS.each do |offset|
            t = sq + offset
            next unless (t & 0x88) == 0
            p = squares[t]
            mob += 1 if p == EMPTY || (p & 8) != color
          end
          mob_bonus = (mob - 4) * KNIGHT_MOBILITY
          # King tropism
          if color == 0
            score += mob_bonus
            dist = (f - bkf).abs + (r - bkr).abs
            score += (7 - dist) * KING_TROPISM[KNIGHT] if dist < 7
          else
            score -= mob_bonus
            dist = (f - wkf).abs + (r - wkr).abs
            score -= (7 - dist) * KING_TROPISM[KNIGHT] if dist < 7
          end

        elsif pt == BISHOP
          # Mobility
          f = sq & 7
          r = sq >> 4
          mob = 0
          BISHOP_OFFSETS.each do |offset|
            t = sq + offset
            while (t & 0x88) == 0
              p = squares[t]
              if p == EMPTY
                mob += 1
              else
                mob += 1 if (p & 8) != color
                break
              end
              t += offset
            end
          end
          mob_bonus = (mob - 7) * BISHOP_MOBILITY
          if color == 0
            score += mob_bonus
            dist = (f - bkf).abs + (r - bkr).abs
            score += (7 - dist) * KING_TROPISM[BISHOP] if dist < 7
          else
            score -= mob_bonus
            dist = (f - wkf).abs + (r - wkr).abs
            score -= (7 - dist) * KING_TROPISM[BISHOP] if dist < 7
          end

        elsif pt == ROOK
          f = sq & 7
          r = sq >> 4
          if color == 0
            if wpf[f] == 0
              score += bpf[f] == 0 ? ROOK_OPEN_FILE_BONUS : ROOK_SEMI_OPEN_BONUS
            end
            score += ROOK_SEVENTH_BONUS if r == 6
          else
            if bpf[f] == 0
              score -= wpf[f] == 0 ? ROOK_OPEN_FILE_BONUS : ROOK_SEMI_OPEN_BONUS
            end
            score -= ROOK_SEVENTH_BONUS if r == 1
          end
          # Mobility
          mob = 0
          ROOK_OFFSETS.each do |offset|
            t = sq + offset
            while (t & 0x88) == 0
              p = squares[t]
              if p == EMPTY
                mob += 1
              else
                mob += 1 if (p & 8) != color
                break
              end
              t += offset
            end
          end
          mob_bonus = (mob - 7) * ROOK_MOBILITY
          if color == 0
            score += mob_bonus
            dist = (f - bkf).abs + (r - bkr).abs
            score += (7 - dist) * KING_TROPISM[ROOK] if dist < 7
          else
            score -= mob_bonus
            dist = (f - wkf).abs + (r - wkr).abs
            score -= (7 - dist) * KING_TROPISM[ROOK] if dist < 7
          end

        elsif pt == QUEEN
          f = sq & 7
          r = sq >> 4
          if color == 0
            dist = (f - bkf).abs + (r - bkr).abs
            score += (7 - dist) * KING_TROPISM[QUEEN] if dist < 7
          else
            dist = (f - wkf).abs + (r - wkr).abs
            score -= (7 - dist) * KING_TROPISM[QUEEN] if dist < 7
          end
        end

        sq += 1
      end

      # King safety: pawn shield + open file penalty (middlegame only)
      if board.phase > 6
        [-1, 0, 1].each do |df|
          sf = wkf + df
          next if sf < 0 || sf > 7
          sr = wkr + 1
          2.times do
            break if sr > 7
            if squares[(sr << 4) | sf] == W_PAWN
              score += PAWN_SHIELD_BONUS; break
            end
            sr += 1
          end
        end
        score += KING_OPEN_FILE_PENALTY if wpf[wkf] == 0

        [-1, 0, 1].each do |df|
          sf = bkf + df
          next if sf < 0 || sf > 7
          sr = bkr - 1
          2.times do
            break if sr < 0
            if squares[(sr << 4) | sf] == B_PAWN
              score -= PAWN_SHIELD_BONUS; break
            end
            sr -= 1
          end
        end
        score -= KING_OPEN_FILE_PENALTY if bpf[bkf] == 0
      end

      score += board.side == WHITE ? TEMPO_BONUS : -TEMPO_BONUS
      board.side == WHITE ? score : -score
    end
  end
end
