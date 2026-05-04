# frozen_string_literal: true

require_relative "test_helper"

class TestBoard < Minitest::Test
  include ChessEngine

  def test_initial_position_fen
    board = Board.new
    assert_equal START_FEN, board.to_fen
  end

  def test_side_to_move
    board = Board.new
    assert_equal WHITE, board.side
  end

  def test_castling_rights
    board = Board.new
    assert_equal 0x0F, board.castling
  end

  def test_fen_roundtrip
    fens = [
      START_FEN,
      "rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq e3 0 1",
      "r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1",
      "8/2p5/3p4/KP5r/1R3p1k/8/4P1P1/8 w - - 0 1",
      "r3k2r/Pppp1ppp/1b3nbN/nP6/BBP1P3/q4N2/Pp1P2PP/R2Q1RK1 w kq - 0 1"
    ]

    fens.each do |fen|
      board = Board.new(fen)
      assert_equal fen, board.to_fen, "FEN roundtrip failed for: #{fen}"
    end
  end

  def test_make_unmake_preserves_fen
    board = Board.new
    original_fen = board.to_fen

    moves = MoveGenerator.generate_legal(board)
    moves.each do |move|
      board.make_move(move)
      board.unmake_move(move)
      assert_equal original_fen, board.to_fen,
        "FEN changed after make/unmake of #{move.to_uci}"
    end
  end

  def test_king_position_tracking
    board = Board.new
    assert_equal E1, board.king_sq[0]  # White king
    assert_equal E8, board.king_sq[1]  # Black king
  end

  def test_zobrist_hash_consistency
    board = Board.new
    original_hash = board.hash_key

    moves = MoveGenerator.generate_legal(board)
    moves.each do |move|
      board.make_move(move)
      board.unmake_move(move)
      assert_equal original_hash, board.hash_key,
        "Hash changed after make/unmake of #{move.to_uci}"
    end
  end

  def test_ep_square_from_fen
    board = Board.new("rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq e3 0 1")
    assert_equal E3, board.ep_square
  end
end
