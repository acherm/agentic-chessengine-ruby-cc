# frozen_string_literal: true

module ChessEngine
  module Attack
    # SEE piece values indexed by piece type
    SEE_VALUES = [0, 100, 320, 330, 500, 900, 20000].freeze

    @see_used = Array.new(128, 0)
    @see_gen = 0
    @see_gain = Array.new(32, 0)

    module_function

    # Is the given square attacked by the given color?
    def square_attacked?(board, sq, by_color)
      squares = board.squares

      # Pawn attacks
      if by_color == WHITE
        # White pawns attack from below
        test = sq + SW
        return true if (test & 0x88) == 0 && squares[test] == W_PAWN
        test = sq + SE
        return true if (test & 0x88) == 0 && squares[test] == W_PAWN
      else
        # Black pawns attack from above
        test = sq + NW
        return true if (test & 0x88) == 0 && squares[test] == B_PAWN
        test = sq + NE
        return true if (test & 0x88) == 0 && squares[test] == B_PAWN
      end

      # Knight attacks
      enemy_knight = KNIGHT | by_color
      KNIGHT_OFFSETS.each do |offset|
        test = sq + offset
        next unless (test & 0x88) == 0
        return true if squares[test] == enemy_knight
      end

      # King attacks
      enemy_king = KING | by_color
      KING_OFFSETS.each do |offset|
        test = sq + offset
        next unless (test & 0x88) == 0
        return true if squares[test] == enemy_king
      end

      # Bishop/Queen attacks (diagonals)
      enemy_bishop = BISHOP | by_color
      enemy_queen = QUEEN | by_color
      BISHOP_OFFSETS.each do |offset|
        test = sq + offset
        while (test & 0x88) == 0
          p = squares[test]
          if p != EMPTY
            return true if p == enemy_bishop || p == enemy_queen
            break
          end
          test += offset
        end
      end

      # Rook/Queen attacks (files/ranks)
      enemy_rook = ROOK | by_color
      ROOK_OFFSETS.each do |offset|
        test = sq + offset
        while (test & 0x88) == 0
          p = squares[test]
          if p != EMPTY
            return true if p == enemy_rook || p == enemy_queen
            break
          end
          test += offset
        end
      end

      false
    end

    # Static Exchange Evaluation
    # Returns the material gain/loss from a capture exchange on a square
    def see(board, move)
      to = move.to

      # EP is pawn x pawn, equal exchange
      return 0 if move.flag == FLAG_EP

      # Non-capture
      return 0 if move.captured == EMPTY

      squares = board.squares
      @see_gen += 1
      gen = @see_gen
      sb = @see_used
      gain = @see_gain

      d = 0
      gain[0] = SEE_VALUES[move.captured & 7]

      current_val = SEE_VALUES[move.piece & 7]
      sb[move.from] = gen

      side = (move.piece & 8) ^ 8 # opponent moves next

      loop do
        d += 1
        gain[d] = current_val - gain[d - 1]

        # Find least valuable attacker for side
        result = lva_attacker(squares, to, side, sb, gen)
        break unless result

        from_sq, pt = result
        sb[from_sq] = gen
        current_val = SEE_VALUES[pt]
        side ^= 8
      end

      # Negamax walk-back: C equivalent of `while(--d) gain[d-1] = -max(-gain[d-1], gain[d])`
      d -= 1
      while d > 0
        neg = -gain[d - 1]
        g = gain[d]
        gain[d - 1] = -(neg > g ? neg : g)
        d -= 1
      end

      gain[0]
    end

    # Find the least valuable attacker of sq by by_color, skipping used squares
    def lva_attacker(squares, sq, by_color, used, gen)
      # Pawns (value 100)
      if by_color == WHITE
        test = sq + SW
        return [test, PAWN] if (test & 0x88) == 0 && used[test] != gen && squares[test] == W_PAWN
        test = sq + SE
        return [test, PAWN] if (test & 0x88) == 0 && used[test] != gen && squares[test] == W_PAWN
      else
        test = sq + NW
        return [test, PAWN] if (test & 0x88) == 0 && used[test] != gen && squares[test] == B_PAWN
        test = sq + NE
        return [test, PAWN] if (test & 0x88) == 0 && used[test] != gen && squares[test] == B_PAWN
      end

      # Knights (value 320)
      enemy_knight = KNIGHT | by_color
      KNIGHT_OFFSETS.each do |offset|
        test = sq + offset
        next if (test & 0x88) != 0 || used[test] == gen
        return [test, KNIGHT] if squares[test] == enemy_knight
      end

      # Bishops on diagonals (value 330)
      enemy_bishop = BISHOP | by_color
      BISHOP_OFFSETS.each do |offset|
        test = sq + offset
        while (test & 0x88) == 0
          if used[test] != gen
            p = squares[test]
            if p != EMPTY
              return [test, BISHOP] if p == enemy_bishop
              break
            end
          end
          test += offset
        end
      end

      # Rooks on files/ranks (value 500)
      enemy_rook = ROOK | by_color
      ROOK_OFFSETS.each do |offset|
        test = sq + offset
        while (test & 0x88) == 0
          if used[test] != gen
            p = squares[test]
            if p != EMPTY
              return [test, ROOK] if p == enemy_rook
              break
            end
          end
          test += offset
        end
      end

      # Queens on all rays (value 900)
      enemy_queen = QUEEN | by_color
      KING_OFFSETS.each do |offset|
        test = sq + offset
        while (test & 0x88) == 0
          if used[test] != gen
            p = squares[test]
            if p != EMPTY
              return [test, QUEEN] if p == enemy_queen
              break
            end
          end
          test += offset
        end
      end

      # King (value 20000) - adjacent only
      enemy_king = KING | by_color
      KING_OFFSETS.each do |offset|
        test = sq + offset
        next if (test & 0x88) != 0 || used[test] == gen
        return [test, KING] if squares[test] == enemy_king
      end

      nil
    end
  end
end
