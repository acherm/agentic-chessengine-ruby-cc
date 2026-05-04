# frozen_string_literal: true

module ChessEngine
  class Board
    attr_reader :squares, :side, :castling, :ep_square, :halfmove, :fullmove
    attr_reader :king_sq, :hash_key, :history, :hash_history
    attr_reader :mg_score, :eg_score, :phase
    attr_reader :w_pawn_files, :b_pawn_files, :w_bishops, :b_bishops

    # History array indices
    H_CASTLING  = 0
    H_EP_SQUARE = 1
    H_HALFMOVE  = 2
    H_HASH_KEY  = 3
    H_CAPTURED  = 4
    H_MG_SCORE  = 5
    H_EG_SCORE  = 6
    H_PHASE     = 7
    H_W_BISHOPS = 8
    H_B_BISHOPS = 9

    def initialize(fen = START_FEN)
      @squares = Array.new(128, EMPTY)
      @king_sq = [0, 0]
      @history = []
      @hash_key = 0
      @hash_history = []
      @mg_score = 0
      @eg_score = 0
      @phase = 0
      @w_pawn_files = Array.new(8, 0)
      @b_pawn_files = Array.new(8, 0)
      @w_bishops = 0
      @b_bishops = 0
      load_fen(fen)
    end

    def load_fen(fen)
      parts = fen.split
      board_str, side_str, castle_str, ep_str, half_str, full_str = parts

      @squares.fill(EMPTY)
      @mg_score = 0
      @eg_score = 0
      @phase = 0
      @w_pawn_files.fill(0)
      @b_pawn_files.fill(0)
      @w_bishops = 0
      @b_bishops = 0

      rank = 7
      file = 0
      board_str.each_char do |c|
        if c == '/'
          rank -= 1
          file = 0
        elsif c >= '1' && c <= '8'
          file += c.to_i
        else
          piece = CHAR_TO_PIECE[c]
          sq = (rank << 4) | file
          @squares[sq] = piece
          pt = piece & 7
          color = piece & 8
          @king_sq[color >> 3] = sq if pt == KING
          add_piece_eval(piece, pt, color, sq)
          file += 1
        end
      end

      @side = (side_str == 'w') ? WHITE : BLACK
      @castling = 0
      castle_str.each_char do |c|
        case c
        when 'K' then @castling |= CASTLE_WK
        when 'Q' then @castling |= CASTLE_WQ
        when 'k' then @castling |= CASTLE_BK
        when 'q' then @castling |= CASTLE_BQ
        end
      end

      @ep_square = (ep_str == '-') ? -1 : ChessEngine.algebraic_to_sq(ep_str)
      @halfmove = (half_str || '0').to_i
      @fullmove = (full_str || '1').to_i

      @hash_key = compute_hash
      @hash_history = [@hash_key]
    end

    def to_fen
      fen = ""
      7.downto(0) do |rank|
        empty = 0
        8.times do |file|
          sq = (rank << 4) | file
          piece = @squares[sq]
          if piece == EMPTY
            empty += 1
          else
            fen += empty.to_s if empty > 0
            empty = 0
            fen += PIECE_TO_CHAR[piece]
          end
        end
        fen += empty.to_s if empty > 0
        fen += '/' if rank > 0
      end

      fen += @side == WHITE ? ' w ' : ' b '

      castle_str = ""
      castle_str += 'K' if (@castling & CASTLE_WK) != 0
      castle_str += 'Q' if (@castling & CASTLE_WQ) != 0
      castle_str += 'k' if (@castling & CASTLE_BK) != 0
      castle_str += 'q' if (@castling & CASTLE_BQ) != 0
      castle_str = '-' if castle_str.empty?
      fen += castle_str

      fen += ' '
      fen += @ep_square == -1 ? '-' : ChessEngine.sq_to_algebraic(@ep_square)
      fen += " #{@halfmove} #{@fullmove}"
      fen
    end

    def make_move(move)
      from = move.from
      to = move.to
      piece = move.piece
      captured = move.captured
      flag = move.flag
      pt = piece & 7
      color = piece & 8

      @history.push([
        @castling, @ep_square, @halfmove, @hash_key, captured,
        @mg_score, @eg_score, @phase, @w_bishops, @b_bishops
      ])

      # Remove piece from origin
      @hash_key ^= Zobrist.hash_piece(piece, from)
      @squares[from] = EMPTY
      remove_piece_eval(piece, pt, color, from)

      # Handle captures
      if captured != EMPTY && flag != FLAG_EP
        @hash_key ^= Zobrist.hash_piece(captured, to)
        remove_piece_eval(captured, captured & 7, captured & 8, to)
      end

      # Handle en passant capture
      if flag == FLAG_EP
        if color == WHITE
          cap_sq = to + SOUTH
          cap_piece = B_PAWN
        else
          cap_sq = to + NORTH
          cap_piece = W_PAWN
        end
        @hash_key ^= Zobrist.hash_piece(cap_piece, cap_sq)
        @squares[cap_sq] = EMPTY
        remove_piece_eval(cap_piece, PAWN, cap_piece & 8, cap_sq)
      end

      # Place piece on destination
      if flag >= FLAG_PROMO_N
        promo_pt = move.promotion_piece
        promo_piece = promo_pt | color
        @squares[to] = promo_piece
        @hash_key ^= Zobrist.hash_piece(promo_piece, to)
        add_piece_eval(promo_piece, promo_pt, color, to)
      else
        @squares[to] = piece
        @hash_key ^= Zobrist.hash_piece(piece, to)
        add_piece_eval(piece, pt, color, to)
      end

      @king_sq[color >> 3] = to if pt == KING

      # Castling rook
      if flag == FLAG_CASTLE_K
        if color == WHITE
          @squares[H1] = EMPTY; @squares[F1] = W_ROOK
          @hash_key ^= Zobrist.hash_piece(W_ROOK, H1) ^ Zobrist.hash_piece(W_ROOK, F1)
          remove_piece_eval(W_ROOK, ROOK, WHITE, H1)
          add_piece_eval(W_ROOK, ROOK, WHITE, F1)
        else
          @squares[H8] = EMPTY; @squares[F8] = B_ROOK
          @hash_key ^= Zobrist.hash_piece(B_ROOK, H8) ^ Zobrist.hash_piece(B_ROOK, F8)
          remove_piece_eval(B_ROOK, ROOK, BLACK, H8)
          add_piece_eval(B_ROOK, ROOK, BLACK, F8)
        end
      elsif flag == FLAG_CASTLE_Q
        if color == WHITE
          @squares[A1] = EMPTY; @squares[D1] = W_ROOK
          @hash_key ^= Zobrist.hash_piece(W_ROOK, A1) ^ Zobrist.hash_piece(W_ROOK, D1)
          remove_piece_eval(W_ROOK, ROOK, WHITE, A1)
          add_piece_eval(W_ROOK, ROOK, WHITE, D1)
        else
          @squares[A8] = EMPTY; @squares[D8] = B_ROOK
          @hash_key ^= Zobrist.hash_piece(B_ROOK, A8) ^ Zobrist.hash_piece(B_ROOK, D8)
          remove_piece_eval(B_ROOK, ROOK, BLACK, A8)
          add_piece_eval(B_ROOK, ROOK, BLACK, D8)
        end
      end

      # Castling rights
      @hash_key ^= Zobrist.hash_castle(@castling)
      @castling &= CASTLING_MASK[from] & CASTLING_MASK[to]
      @hash_key ^= Zobrist.hash_castle(@castling)

      # En passant
      @hash_key ^= Zobrist.hash_ep(@ep_square)
      @ep_square = (flag == FLAG_DOUBLE) ? (color == WHITE ? from + NORTH : from + SOUTH) : -1
      @hash_key ^= Zobrist.hash_ep(@ep_square)

      # Halfmove clock
      @halfmove = (pt == PAWN || captured != EMPTY) ? 0 : @halfmove + 1
      @fullmove += 1 if color == BLACK

      @side ^= 8
      @hash_key ^= Zobrist.hash_side
      @hash_history.push(@hash_key)
    end

    def unmake_move(move)
      @hash_history.pop
      @side ^= 8

      from = move.from
      to = move.to
      piece = move.piece
      flag = move.flag
      pt = piece & 7
      color = piece & 8

      state = @history.pop
      captured = state[H_CAPTURED]

      @castling  = state[H_CASTLING]
      @ep_square = state[H_EP_SQUARE]
      @halfmove  = state[H_HALFMOVE]
      @hash_key  = state[H_HASH_KEY]
      @mg_score  = state[H_MG_SCORE]
      @eg_score  = state[H_EG_SCORE]
      @phase     = state[H_PHASE]
      @w_bishops = state[H_W_BISHOPS]
      @b_bishops = state[H_B_BISHOPS]
      @fullmove -= 1 if color == BLACK

      @squares[from] = piece
      @squares[to] = EMPTY

      # Restore pawn file counts
      if pt == PAWN
        f_from = from & 7
        f_to = to & 7
        if color == WHITE
          @w_pawn_files[f_to] -= 1
          @w_pawn_files[f_from] += 1
        else
          @b_pawn_files[f_to] -= 1
          @b_pawn_files[f_from] += 1
        end
      end

      # Handle promotion: pawn went to to_file as non-pawn
      if flag >= FLAG_PROMO_N && pt == PAWN
        # Pawn file was decremented from from_file in make_move's remove
        # and the promoted piece (non-pawn) was added — no pawn file change for to
        # But we already restored from_file above. The to_file pawn count
        # was never incremented (promo piece isn't pawn), so no fix needed.
        # BUT: we decremented f_to above thinking a pawn moved there.
        # Fix: undo the f_to decrement since no pawn was actually placed there
        if color == WHITE
          @w_pawn_files[to & 7] += 1
        else
          @b_pawn_files[to & 7] += 1
        end
      end

      if flag == FLAG_EP
        if color == WHITE
          @squares[to + SOUTH] = B_PAWN
          @b_pawn_files[to & 7] += 1
        else
          @squares[to + NORTH] = W_PAWN
          @w_pawn_files[to & 7] += 1
        end
      elsif captured != EMPTY
        @squares[to] = captured
        cpt = captured & 7
        if cpt == PAWN
          cf = to & 7
          if (captured & 8) == 0
            @w_pawn_files[cf] += 1
          else
            @b_pawn_files[cf] += 1
          end
        end
      end

      @king_sq[color >> 3] = from if pt == KING

      if flag == FLAG_CASTLE_K
        if color == WHITE
          @squares[F1] = EMPTY; @squares[H1] = W_ROOK
        else
          @squares[F8] = EMPTY; @squares[H8] = B_ROOK
        end
      elsif flag == FLAG_CASTLE_Q
        if color == WHITE
          @squares[D1] = EMPTY; @squares[A1] = W_ROOK
        else
          @squares[D8] = EMPTY; @squares[A8] = B_ROOK
        end
      end
    end

    def make_null_move
      @history.push([
        @castling, @ep_square, @halfmove, @hash_key, EMPTY,
        @mg_score, @eg_score, @phase, @w_bishops, @b_bishops
      ])
      @hash_key ^= Zobrist.hash_ep(@ep_square)
      @ep_square = -1
      @hash_key ^= Zobrist.hash_ep(@ep_square)
      @side ^= 8
      @hash_key ^= Zobrist.hash_side
      @halfmove += 1
      @hash_history.push(@hash_key)
    end

    def unmake_null_move
      @hash_history.pop
      state = @history.pop
      @hash_key  = state[H_HASH_KEY]
      @ep_square = state[H_EP_SQUARE]
      @halfmove  = state[H_HALFMOVE]
      @side ^= 8
    end

    def in_check?(color = @side)
      Attack.square_attacked?(self, @king_sq[color >> 3], color ^ 8)
    end

    def make_move_if_legal(move)
      make_move(move)
      if in_check?(@side ^ 8)
        unmake_move(move)
        return false
      end
      true
    end

    def repetition?
      return false if @halfmove < 4
      key = @hash_key
      i = @hash_history.length - 3
      limit = @hash_history.length - 1 - @halfmove
      limit = 0 if limit < 0
      while i >= limit
        return true if @hash_history[i] == key
        i -= 2
      end
      false
    end

    def tapered_score
      p = @phase
      p = PST::MAX_PHASE if p > PST::MAX_PHASE
      (@mg_score * p + @eg_score * (PST::MAX_PHASE - p)) / PST::MAX_PHASE
    end

    def find_move_from_uci(uci_str)
      from = ChessEngine.algebraic_to_sq(uci_str[0..1])
      to = ChessEngine.algebraic_to_sq(uci_str[2..3])
      promo = uci_str[4]

      moves = MoveGenerator.generate(self)
      moves.find do |m|
        m.from == from && m.to == to &&
          if promo
            case promo
            when 'q' then m.flag == FLAG_PROMO_Q
            when 'r' then m.flag == FLAG_PROMO_R
            when 'b' then m.flag == FLAG_PROMO_B
            when 'n' then m.flag == FLAG_PROMO_N
            else false
            end
          else
            !m.promotion?
          end
      end
    end

    def display
      puts
      7.downto(0) do |rank|
        print "  #{rank + 1}  "
        8.times do |file|
          sq = (rank << 4) | file
          piece = @squares[sq]
          print piece == EMPTY ? '. ' : "#{PIECE_TO_CHAR[piece]} "
        end
        puts
      end
      puts "     a b c d e f g h"
      puts "  Side: #{@side == WHITE ? 'White' : 'Black'}"
      puts "  FEN: #{to_fen}"
      puts
    end

    private

    def add_piece_eval(piece, pt, color, sq)
      mg_pst = PST::MG_TABLES[piece]
      eg_pst = PST::EG_TABLES[piece]
      mg_val = PST::MG_PIECE_VALUE[pt] + (mg_pst ? mg_pst[sq] : 0)
      eg_val = PST::EG_PIECE_VALUE[pt] + (eg_pst ? eg_pst[sq] : 0)

      if color == WHITE
        @mg_score += mg_val
        @eg_score += eg_val
        @w_bishops += 1 if pt == BISHOP
        @w_pawn_files[sq & 7] += 1 if pt == PAWN
      else
        @mg_score -= mg_val
        @eg_score -= eg_val
        @b_bishops += 1 if pt == BISHOP
        @b_pawn_files[sq & 7] += 1 if pt == PAWN
      end
      @phase += PST::PHASE_WEIGHTS[pt] || 0
    end

    def remove_piece_eval(piece, pt, color, sq)
      mg_pst = PST::MG_TABLES[piece]
      eg_pst = PST::EG_TABLES[piece]
      mg_val = PST::MG_PIECE_VALUE[pt] + (mg_pst ? mg_pst[sq] : 0)
      eg_val = PST::EG_PIECE_VALUE[pt] + (eg_pst ? eg_pst[sq] : 0)

      if color == WHITE
        @mg_score -= mg_val
        @eg_score -= eg_val
        @w_bishops -= 1 if pt == BISHOP
        @w_pawn_files[sq & 7] -= 1 if pt == PAWN
      else
        @mg_score += mg_val
        @eg_score += eg_val
        @b_bishops -= 1 if pt == BISHOP
        @b_pawn_files[sq & 7] -= 1 if pt == PAWN
      end
      @phase -= PST::PHASE_WEIGHTS[pt] || 0
    end

    def compute_hash
      h = 0
      128.times do |sq|
        next if (sq & 0x88) != 0
        piece = @squares[sq]
        h ^= Zobrist.hash_piece(piece, sq) if piece != EMPTY
      end
      h ^= Zobrist.hash_side if @side == BLACK
      h ^= Zobrist.hash_castle(@castling)
      h ^= Zobrist.hash_ep(@ep_square)
      h
    end
  end
end
