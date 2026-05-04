# frozen_string_literal: true

module ChessEngine
  module Zobrist
    # Deterministic PRNG for reproducible keys
    @rng = Random.new(0xDEADBEEF)

    # piece_keys[piece][square] — piece is 1..14 (skip 0,7,8), square is 0x88 index
    @piece_keys = Array.new(15) { Array.new(128) { @rng.rand(2**64) } }

    # Side to move
    @side_key = @rng.rand(2**64)

    # Castling rights (16 combinations)
    @castle_keys = Array.new(16) { @rng.rand(2**64) }

    # En passant file (8 files + 1 for no EP)
    @ep_keys = Array.new(9) { @rng.rand(2**64) }

    class << self
      attr_reader :piece_keys, :side_key, :castle_keys, :ep_keys
    end

    module_function

    def hash_piece(piece, sq)
      @piece_keys[piece][sq]
    end

    def hash_side
      @side_key
    end

    def hash_castle(rights)
      @castle_keys[rights]
    end

    def hash_ep(sq)
      if sq == -1
        @ep_keys[8]
      else
        @ep_keys[ChessEngine.file_of(sq)]
      end
    end
  end
end
