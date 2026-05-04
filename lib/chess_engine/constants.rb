# frozen_string_literal: true

module ChessEngine
  # Piece types (0-6)
  EMPTY  = 0
  PAWN   = 1
  KNIGHT = 2
  BISHOP = 3
  ROOK   = 4
  QUEEN  = 5
  KING   = 6

  # Colors
  WHITE = 0
  BLACK = 8

  # White pieces
  W_PAWN   = PAWN
  W_KNIGHT = KNIGHT
  W_BISHOP = BISHOP
  W_ROOK   = ROOK
  W_QUEEN  = QUEEN
  W_KING   = KING

  # Black pieces (color bit = 8)
  B_PAWN   = BLACK | PAWN
  B_KNIGHT = BLACK | KNIGHT
  B_BISHOP = BLACK | BISHOP
  B_ROOK   = BLACK | ROOK
  B_QUEEN  = BLACK | QUEEN
  B_KING   = BLACK | KING

  # 0x88 square indices for named squares
  # Rank 1: 0x00..0x07, Rank 2: 0x10..0x17, etc.
  A1 = 0x00; B1 = 0x01; C1 = 0x02; D1 = 0x03
  E1 = 0x04; F1 = 0x05; G1 = 0x06; H1 = 0x07
  A2 = 0x10; B2 = 0x11; C2 = 0x12; D2 = 0x13
  E2 = 0x14; F2 = 0x15; G2 = 0x16; H2 = 0x17
  A3 = 0x20; B3 = 0x21; C3 = 0x22; D3 = 0x23
  E3 = 0x24; F3 = 0x25; G3 = 0x26; H3 = 0x27
  A4 = 0x30; B4 = 0x31; C4 = 0x32; D4 = 0x33
  E4 = 0x34; F4 = 0x35; G4 = 0x36; H4 = 0x37
  A5 = 0x40; B5 = 0x41; C5 = 0x42; D5 = 0x43
  E5 = 0x44; F5 = 0x45; G5 = 0x46; H5 = 0x47
  A6 = 0x50; B6 = 0x51; C6 = 0x52; D6 = 0x53
  E6 = 0x54; F6 = 0x55; G6 = 0x56; H6 = 0x57
  A7 = 0x60; B7 = 0x61; C7 = 0x62; D7 = 0x63
  E7 = 0x64; F7 = 0x65; G7 = 0x66; H7 = 0x67
  A8 = 0x70; B8 = 0x71; C8 = 0x72; D8 = 0x73
  E8 = 0x74; F8 = 0x75; G8 = 0x76; H8 = 0x77

  # Direction offsets for 0x88
  NORTH = 16
  SOUTH = -16
  EAST  = 1
  WEST  = -1
  NE = 17
  NW = 15
  SE = -15
  SW = -17

  # Knight move offsets
  KNIGHT_OFFSETS = [33, 31, 18, 14, -33, -31, -18, -14].freeze

  # King move offsets
  KING_OFFSETS = [NORTH, SOUTH, EAST, WEST, NE, NW, SE, SW].freeze

  # Sliding piece directions
  BISHOP_OFFSETS = [NE, NW, SE, SW].freeze
  ROOK_OFFSETS   = [NORTH, SOUTH, EAST, WEST].freeze
  QUEEN_OFFSETS  = KING_OFFSETS

  # Move flags
  FLAG_NONE       = 0
  FLAG_DOUBLE     = 1  # Double pawn push
  FLAG_EP         = 2  # En passant capture
  FLAG_CASTLE_K   = 3  # Kingside castle
  FLAG_CASTLE_Q   = 4  # Queenside castle
  FLAG_PROMO_N    = 5
  FLAG_PROMO_B    = 6
  FLAG_PROMO_R    = 7
  FLAG_PROMO_Q    = 8

  # Castling rights bitmask
  CASTLE_WK = 1
  CASTLE_WQ = 2
  CASTLE_BK = 4
  CASTLE_BQ = 8

  # Castling rights mask table: indexed by 0x88 square
  # When a piece moves from/to a square, AND castling rights with this mask
  CASTLING_MASK = Array.new(128, 0x0F)
  CASTLING_MASK[A1] = ~CASTLE_WQ & 0x0F
  CASTLING_MASK[E1] = ~(CASTLE_WK | CASTLE_WQ) & 0x0F
  CASTLING_MASK[H1] = ~CASTLE_WK & 0x0F
  CASTLING_MASK[A8] = ~CASTLE_BQ & 0x0F
  CASTLING_MASK[E8] = ~(CASTLE_BK | CASTLE_BQ) & 0x0F
  CASTLING_MASK[H8] = ~CASTLE_BK & 0x0F
  CASTLING_MASK.freeze

  # Piece characters for FEN
  PIECE_TO_CHAR = {
    W_PAWN => 'P', W_KNIGHT => 'N', W_BISHOP => 'B',
    W_ROOK => 'R', W_QUEEN => 'Q', W_KING => 'K',
    B_PAWN => 'p', B_KNIGHT => 'n', B_BISHOP => 'b',
    B_ROOK => 'r', B_QUEEN => 'q', B_KING => 'k'
  }.freeze

  CHAR_TO_PIECE = PIECE_TO_CHAR.invert.freeze

  # Piece values for MVV-LVA and evaluation
  PIECE_VALUES = {
    PAWN => 100, KNIGHT => 320, BISHOP => 330,
    ROOK => 500, QUEEN => 900, KING => 20000
  }.freeze

  INFINITY = 999999
  MATE_SCORE = 100000

  # FEN for starting position
  START_FEN = "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1"

  module_function

  def on_board?(sq)
    (sq & 0x88) == 0
  end

  def file_of(sq)
    sq & 7
  end

  def rank_of(sq)
    sq >> 4
  end

  def sq_to_algebraic(sq)
    "#{('a'.ord + file_of(sq)).chr}#{rank_of(sq) + 1}"
  end

  def algebraic_to_sq(str)
    file = str[0].ord - 'a'.ord
    rank = str[1].to_i - 1
    (rank << 4) | file
  end

  def piece_type(piece)
    piece & 7
  end

  def piece_color(piece)
    piece & 8
  end
end
