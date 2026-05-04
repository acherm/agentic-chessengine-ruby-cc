# frozen_string_literal: true

module ChessEngine
  module MoveGenerator
    module_function

    def generate(board, captures_only: false)
      moves = []
      side = board.side
      squares = board.squares
      enemy = side ^ 8

      128.times do |sq|
        next if (sq & 0x88) != 0
        piece = squares[sq]
        next if piece == EMPTY
        next if ChessEngine.piece_color(piece) != side

        pt = ChessEngine.piece_type(piece)

        case pt
        when PAWN
          generate_pawn_moves(board, sq, piece, side, enemy, moves, captures_only)
        when KNIGHT
          generate_knight_moves(board, sq, piece, side, moves, captures_only)
        when BISHOP
          generate_sliding_moves(board, sq, piece, side, BISHOP_OFFSETS, moves, captures_only)
        when ROOK
          generate_sliding_moves(board, sq, piece, side, ROOK_OFFSETS, moves, captures_only)
        when QUEEN
          generate_sliding_moves(board, sq, piece, side, QUEEN_OFFSETS, moves, captures_only)
        when KING
          generate_king_moves(board, sq, piece, side, moves, captures_only)
        end
      end

      moves
    end

    def generate_legal(board)
      moves = generate(board)
      legal = []
      moves.each do |move|
        board.make_move(move)
        unless board.in_check?(board.side ^ 8)
          legal << move
        end
        board.unmake_move(move)
      end
      legal
    end

    def generate_pawn_moves(board, sq, piece, side, enemy, moves, captures_only)
      squares = board.squares

      if side == WHITE
        forward = NORTH
        start_rank = 1
        promo_rank = 7
        cap_dirs = [NE, NW]
      else
        forward = SOUTH
        start_rank = 6
        promo_rank = 0
        cap_dirs = [SE, SW]
      end

      # Forward moves (non-captures)
      to = sq + forward
      if ChessEngine.on_board?(to) && squares[to] == EMPTY
        if ChessEngine.rank_of(to) == promo_rank
          # Always generate promotions (even in captures_only mode)
          moves << Move.new(sq, to, piece, EMPTY, FLAG_PROMO_Q)
          moves << Move.new(sq, to, piece, EMPTY, FLAG_PROMO_R)
          moves << Move.new(sq, to, piece, EMPTY, FLAG_PROMO_B)
          moves << Move.new(sq, to, piece, EMPTY, FLAG_PROMO_N)
        elsif !captures_only
          moves << Move.new(sq, to, piece, EMPTY, FLAG_NONE)
          # Double push
          if ChessEngine.rank_of(sq) == start_rank
            to2 = to + forward
            if squares[to2] == EMPTY
              moves << Move.new(sq, to2, piece, EMPTY, FLAG_DOUBLE)
            end
          end
        end
      end

      # Captures
      cap_dirs.each do |dir|
        to = sq + dir
        next unless ChessEngine.on_board?(to)
        target = squares[to]
        if target != EMPTY && ChessEngine.piece_color(target) == enemy
          if ChessEngine.rank_of(to) == promo_rank
            moves << Move.new(sq, to, piece, target, FLAG_PROMO_Q)
            moves << Move.new(sq, to, piece, target, FLAG_PROMO_R)
            moves << Move.new(sq, to, piece, target, FLAG_PROMO_B)
            moves << Move.new(sq, to, piece, target, FLAG_PROMO_N)
          else
            moves << Move.new(sq, to, piece, target, FLAG_NONE)
          end
        end

        # En passant
        if to == board.ep_square
          moves << Move.new(sq, to, piece, EMPTY, FLAG_EP)
        end
      end
    end

    def generate_knight_moves(board, sq, piece, side, moves, captures_only)
      squares = board.squares
      KNIGHT_OFFSETS.each do |offset|
        to = sq + offset
        next unless ChessEngine.on_board?(to)
        target = squares[to]
        if target == EMPTY
          moves << Move.new(sq, to, piece) unless captures_only
        elsif ChessEngine.piece_color(target) != side
          moves << Move.new(sq, to, piece, target)
        end
      end
    end

    def generate_sliding_moves(board, sq, piece, side, offsets, moves, captures_only)
      squares = board.squares
      offsets.each do |offset|
        to = sq + offset
        while ChessEngine.on_board?(to)
          target = squares[to]
          if target == EMPTY
            moves << Move.new(sq, to, piece) unless captures_only
          else
            if ChessEngine.piece_color(target) != side
              moves << Move.new(sq, to, piece, target)
            end
            break
          end
          to += offset
        end
      end
    end

    def generate_king_moves(board, sq, piece, side, moves, captures_only)
      squares = board.squares

      KING_OFFSETS.each do |offset|
        to = sq + offset
        next unless ChessEngine.on_board?(to)
        target = squares[to]
        if target == EMPTY
          moves << Move.new(sq, to, piece) unless captures_only
        elsif ChessEngine.piece_color(target) != side
          moves << Move.new(sq, to, piece, target)
        end
      end

      return if captures_only

      # Castling
      if side == WHITE
        if (board.castling & CASTLE_WK) != 0
          if squares[F1] == EMPTY && squares[G1] == EMPTY
            unless Attack.square_attacked?(board, E1, BLACK) ||
                   Attack.square_attacked?(board, F1, BLACK) ||
                   Attack.square_attacked?(board, G1, BLACK)
              moves << Move.new(E1, G1, piece, EMPTY, FLAG_CASTLE_K)
            end
          end
        end
        if (board.castling & CASTLE_WQ) != 0
          if squares[D1] == EMPTY && squares[C1] == EMPTY && squares[B1] == EMPTY
            unless Attack.square_attacked?(board, E1, BLACK) ||
                   Attack.square_attacked?(board, D1, BLACK) ||
                   Attack.square_attacked?(board, C1, BLACK)
              moves << Move.new(E1, C1, piece, EMPTY, FLAG_CASTLE_Q)
            end
          end
        end
      else
        if (board.castling & CASTLE_BK) != 0
          if squares[F8] == EMPTY && squares[G8] == EMPTY
            unless Attack.square_attacked?(board, E8, WHITE) ||
                   Attack.square_attacked?(board, F8, WHITE) ||
                   Attack.square_attacked?(board, G8, WHITE)
              moves << Move.new(E8, G8, piece, EMPTY, FLAG_CASTLE_K)
            end
          end
        end
        if (board.castling & CASTLE_BQ) != 0
          if squares[D8] == EMPTY && squares[C8] == EMPTY && squares[B8] == EMPTY
            unless Attack.square_attacked?(board, E8, WHITE) ||
                   Attack.square_attacked?(board, D8, WHITE) ||
                   Attack.square_attacked?(board, C8, WHITE)
              moves << Move.new(E8, C8, piece, EMPTY, FLAG_CASTLE_Q)
            end
          end
        end
      end
    end
  end
end
