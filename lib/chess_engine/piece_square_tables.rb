# frozen_string_literal: true

module ChessEngine
  module PST
    # Phase weights for tapered evaluation
    PHASE_WEIGHTS = { PAWN => 0, KNIGHT => 1, BISHOP => 1, ROOK => 2, QUEEN => 4, KING => 0 }.freeze
    MAX_PHASE = 24

    # MG/EG piece values (centipawns)
    MG_PIECE_VALUE = [0, 82, 337, 365, 477, 1025, 0].freeze  # indexed by piece_type
    EG_PIECE_VALUE = [0, 94, 281, 297, 512,  936, 0].freeze

    # --- Middlegame PSTs (from White's perspective, rank 8 at top) ---
    MG_PAWN = [
       0,  0,  0,  0,  0,  0,  0,  0,
      50, 50, 50, 50, 50, 50, 50, 50,
      10, 10, 20, 30, 30, 20, 10, 10,
       5,  5, 10, 25, 25, 10,  5,  5,
       0,  0,  0, 20, 20,  0,  0,  0,
       5, -5,-10,  0,  0,-10, -5,  5,
       5, 10, 10,-20,-20, 10, 10,  5,
       0,  0,  0,  0,  0,  0,  0,  0
    ].freeze

    MG_KNIGHT = [
      -50,-40,-30,-30,-30,-30,-40,-50,
      -40,-20,  0,  0,  0,  0,-20,-40,
      -30,  0, 10, 15, 15, 10,  0,-30,
      -30,  5, 15, 20, 20, 15,  5,-30,
      -30,  0, 15, 20, 20, 15,  0,-30,
      -30,  5, 10, 15, 15, 10,  5,-30,
      -40,-20,  0,  5,  5,  0,-20,-40,
      -50,-40,-30,-30,-30,-30,-40,-50
    ].freeze

    MG_BISHOP = [
      -20,-10,-10,-10,-10,-10,-10,-20,
      -10,  0,  0,  0,  0,  0,  0,-10,
      -10,  0,  5, 10, 10,  5,  0,-10,
      -10,  5,  5, 10, 10,  5,  5,-10,
      -10,  0, 10, 10, 10, 10,  0,-10,
      -10, 10, 10, 10, 10, 10, 10,-10,
      -10,  5,  0,  0,  0,  0,  5,-10,
      -20,-10,-10,-10,-10,-10,-10,-20
    ].freeze

    MG_ROOK = [
       0,  0,  0,  0,  0,  0,  0,  0,
       5, 10, 10, 10, 10, 10, 10,  5,
      -5,  0,  0,  0,  0,  0,  0, -5,
      -5,  0,  0,  0,  0,  0,  0, -5,
      -5,  0,  0,  0,  0,  0,  0, -5,
      -5,  0,  0,  0,  0,  0,  0, -5,
      -5,  0,  0,  0,  0,  0,  0, -5,
       0,  0,  0,  5,  5,  0,  0,  0
    ].freeze

    MG_QUEEN = [
      -20,-10,-10, -5, -5,-10,-10,-20,
      -10,  0,  0,  0,  0,  0,  0,-10,
      -10,  0,  5,  5,  5,  5,  0,-10,
       -5,  0,  5,  5,  5,  5,  0, -5,
        0,  0,  5,  5,  5,  5,  0, -5,
      -10,  5,  5,  5,  5,  5,  0,-10,
      -10,  0,  5,  0,  0,  0,  0,-10,
      -20,-10,-10, -5, -5,-10,-10,-20
    ].freeze

    MG_KING = [
      -30,-40,-40,-50,-50,-40,-40,-30,
      -30,-40,-40,-50,-50,-40,-40,-30,
      -30,-40,-40,-50,-50,-40,-40,-30,
      -30,-40,-40,-50,-50,-40,-40,-30,
      -20,-30,-30,-40,-40,-30,-30,-20,
      -10,-20,-20,-20,-20,-20,-20,-10,
       20, 20,  0,  0,  0,  0, 20, 20,
       20, 30, 10,  0,  0, 10, 30, 20
    ].freeze

    # --- Endgame PSTs ---
    EG_PAWN = [
       0,  0,  0,  0,  0,  0,  0,  0,
     100,100,100,100,100,100,100,100,
      60, 60, 60, 60, 60, 60, 60, 60,
      40, 40, 40, 40, 40, 40, 40, 40,
      20, 20, 20, 25, 25, 20, 20, 20,
      10, 10, 10, 15, 15, 10, 10, 10,
       5,  5,  5,  5,  5,  5,  5,  5,
       0,  0,  0,  0,  0,  0,  0,  0
    ].freeze

    EG_KNIGHT = [
      -40,-20,-15,-15,-15,-15,-20,-40,
      -20,-10,  0,  5,  5,  0,-10,-20,
      -15,  0, 10, 15, 15, 10,  0,-15,
      -15,  5, 15, 20, 20, 15,  5,-15,
      -15,  5, 15, 20, 20, 15,  5,-15,
      -15,  0, 10, 15, 15, 10,  0,-15,
      -20,-10,  0,  5,  5,  0,-10,-20,
      -40,-20,-15,-15,-15,-15,-20,-40
    ].freeze

    EG_BISHOP = [
      -20,-10,-10,-10,-10,-10,-10,-20,
      -10,  0,  0,  0,  0,  0,  0,-10,
      -10,  0,  5, 10, 10,  5,  0,-10,
      -10,  0, 10, 15, 15, 10,  0,-10,
      -10,  0, 10, 15, 15, 10,  0,-10,
      -10,  0,  5, 10, 10,  5,  0,-10,
      -10,  0,  0,  0,  0,  0,  0,-10,
      -20,-10,-10,-10,-10,-10,-10,-20
    ].freeze

    EG_ROOK = [
       0,  0,  0,  0,  0,  0,  0,  0,
       0,  0,  0,  0,  0,  0,  0,  0,
       0,  0,  0,  0,  0,  0,  0,  0,
       0,  0,  0,  0,  0,  0,  0,  0,
       0,  0,  0,  0,  0,  0,  0,  0,
       0,  0,  0,  0,  0,  0,  0,  0,
       0,  0,  0,  0,  0,  0,  0,  0,
       0,  0,  0,  5,  5,  0,  0,  0
    ].freeze

    EG_QUEEN = [
      -15,-10, -5, -5, -5, -5,-10,-15,
      -10,  0,  5,  5,  5,  5,  0,-10,
       -5,  5,  5,  5,  5,  5,  5, -5,
       -5,  5,  5, 10, 10,  5,  5, -5,
       -5,  5,  5, 10, 10,  5,  5, -5,
       -5,  5,  5,  5,  5,  5,  5, -5,
      -10,  0,  5,  5,  5,  5,  0,-10,
      -15,-10, -5, -5, -5, -5,-10,-15
    ].freeze

    EG_KING = [
      -50,-40,-30,-20,-20,-30,-40,-50,
      -30,-20,-10,  0,  0,-10,-20,-30,
      -30,-10, 20, 30, 30, 20,-10,-30,
      -30,-10, 30, 40, 40, 30,-10,-30,
      -30,-10, 30, 40, 40, 30,-10,-30,
      -30,-10, 20, 30, 30, 20,-10,-30,
      -30,-30,  0,  0,  0,  0,-30,-30,
      -50,-30,-30,-30,-30,-30,-30,-50
    ].freeze

    # Convert 8x8 table to 0x88 indexed lookup (128 entries)
    # Raw tables: row 0 = rank 8, row 7 = rank 1
    def self.to_0x88(table)
      result = Array.new(128, 0)
      8.times do |rank|
        8.times do |file|
          sq = (rank << 4) | file
          result[sq] = table[(7 - rank) * 8 + file]
        end
      end
      result.freeze
    end

    def self.mirror_0x88(table_0x88)
      result = Array.new(128, 0)
      8.times do |rank|
        8.times do |file|
          sq = (rank << 4) | file
          mirror_sq = ((7 - rank) << 4) | file
          result[sq] = table_0x88[mirror_sq]
        end
      end
      result.freeze
    end

    # Build all 0x88 tables
    MG_TABLES = {} # indexed by piece constant
    EG_TABLES = {}

    raw_mg = {
      PAWN => MG_PAWN, KNIGHT => MG_KNIGHT, BISHOP => MG_BISHOP,
      ROOK => MG_ROOK, QUEEN => MG_QUEEN, KING => MG_KING
    }
    raw_eg = {
      PAWN => EG_PAWN, KNIGHT => EG_KNIGHT, BISHOP => EG_BISHOP,
      ROOK => EG_ROOK, QUEEN => EG_QUEEN, KING => EG_KING
    }

    raw_mg.each do |pt, table|
      w = to_0x88(table)
      b = mirror_0x88(w)
      MG_TABLES[pt | WHITE] = w
      MG_TABLES[pt | BLACK] = b
    end

    raw_eg.each do |pt, table|
      w = to_0x88(table)
      b = mirror_0x88(w)
      EG_TABLES[pt | WHITE] = w
      EG_TABLES[pt | BLACK] = b
    end

    MG_TABLES.freeze
    EG_TABLES.freeze

    # Backwards compat: TABLES = MG_TABLES for display/other uses
    TABLES = MG_TABLES
    KING_EG = { WHITE => EG_TABLES[W_KING], BLACK => EG_TABLES[B_KING] }.freeze
  end
end
