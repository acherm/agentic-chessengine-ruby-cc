# frozen_string_literal: true

require_relative "test_helper"

class TestMoveGenerator < Minitest::Test
  include ChessEngine

  def test_initial_position_move_count
    board = Board.new
    moves = MoveGenerator.generate_legal(board)
    assert_equal 20, moves.length, "Starting position should have 20 legal moves"
  end

  def test_captures_generation
    # Position with many captures
    board = Board.new("r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1")
    moves = MoveGenerator.generate(board, captures_only: true)
    captures = moves.select(&:capture?)
    assert captures.length > 0, "Should find captures in Kiwipete position"
  end

  def test_castling_available
    board = Board.new
    moves = MoveGenerator.generate_legal(board)
    castle_moves = moves.select(&:castle?)
    assert_equal 0, castle_moves.length, "No castling in starting position"

    # Position where castling is available
    board = Board.new("r3k2r/pppppppp/8/8/8/8/PPPPPPPP/R3K2R w KQkq - 0 1")
    moves = MoveGenerator.generate_legal(board)
    castle_moves = moves.select(&:castle?)
    assert_equal 2, castle_moves.length, "Both castling should be available"
  end

  def test_en_passant
    board = Board.new("rnbqkbnr/ppp1pppp/8/3pP3/8/8/PPPP1PPP/RNBQKBNR w KQkq d6 0 3")
    moves = MoveGenerator.generate_legal(board)
    ep_moves = moves.select(&:ep?)
    assert_equal 1, ep_moves.length, "Should find en passant capture"
    assert_equal "e5d6", ep_moves[0].to_uci
  end

  def test_promotion
    board = Board.new("8/P7/8/8/8/8/8/4K2k w - - 0 1")
    moves = MoveGenerator.generate_legal(board)
    promo_moves = moves.select(&:promotion?)
    assert_equal 4, promo_moves.length, "Should have 4 promotion options"
  end

  def test_check_evasion
    # King in check, must block or move
    board = Board.new("rnbqkbnr/pppp1ppp/8/4p3/7P/5P2/PPPPP1P1/RNBQKBNR b KQkq - 0 2")
    # Not actually in check — use a real check position:
    board = Board.new("4k3/8/8/8/8/8/8/4K2r w - - 0 1")
    moves = MoveGenerator.generate_legal(board)
    # All moves should escape check
    moves.each do |move|
      board.make_move(move)
      refute board.in_check?(board.side ^ 8), "Move #{move.to_uci} should escape check"
      board.unmake_move(move)
    end
    assert moves.length > 0, "Should have legal moves to escape check"
  end

  def test_stalemate_detection
    board = Board.new("k7/8/1K6/8/8/8/8/8 b - - 0 1")
    moves = MoveGenerator.generate_legal(board)
    # Black king is not in check but might be stalemated depending on position
    # This position: Ka8 with white Kb6 — black has moves a7, b8, b7
    # Let's use a real stalemate
    board = Board.new("k7/8/2K5/8/8/8/8/8 b - - 0 1")
    # Ka8 vs Kc6 — black has a7, b8, b7 — not stalemate either
    # Real stalemate: black king in corner, no moves
    board = Board.new("k7/2Q5/1K6/8/8/8/8/8 b - - 0 1")
    moves = MoveGenerator.generate_legal(board)
    assert_equal 0, moves.length, "Should be stalemate"
    refute board.in_check?, "Should not be in check (stalemate, not checkmate)"
  end

  def test_checkmate_detection
    board = Board.new("k7/1Q6/1K6/8/8/8/8/8 b - - 0 1")
    moves = MoveGenerator.generate_legal(board)
    assert_equal 0, moves.length, "Should be checkmate"
    assert board.in_check?, "Should be in check"
  end
end
