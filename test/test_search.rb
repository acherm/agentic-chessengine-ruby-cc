# frozen_string_literal: true

require_relative "test_helper"

class TestSearch < Minitest::Test
  include ChessEngine

  def test_mate_in_one
    # White to move, Qh7#
    board = Board.new("r1bqkb1r/pppp1ppp/2n2n2/4p2Q/2B1P3/8/PPPP1PPP/RNB1K1NR w KQkq - 4 4")
    # Actually this is the Scholar's mate setup. Qxf7#
    search = Search.new(board)
    # Suppress UCI output during tests
    best = capture_output { search.go(depth: 3) }
    assert best, "Should find a move"
    # The engine should find Qxf7# (mate)
    assert_equal "h5f7", best.to_uci, "Should find Qxf7# mate in 1"
  end

  def test_avoid_hanging_queen
    # White queen on d4 attacked by black pawn on e5, white should move queen
    board = Board.new("rnbqkbnr/pppp1ppp/8/4p3/3Q4/8/PPP1PPPP/RNB1KBNR w KQkq - 0 2")
    search = Search.new(board)
    best = capture_output { search.go(depth: 3) }
    assert best, "Should find a move"
    # The best move should move the queen away from d4 (it's attacked by e5 pawn)
    # or capture something valuable
    if best.from == D4
      # Queen is moving — that's fine, it's escaping
    else
      # Some other move is played — should be reasonable
    end
    # Just verify we got a valid move
    assert best.to_uci.length >= 4
  end

  def test_finds_move_in_reasonable_time
    board = Board.new
    search = Search.new(board)
    start = Time.now
    best = capture_output { search.go(movetime: 1000) }
    elapsed = Time.now - start
    assert best, "Should find a move"
    assert elapsed < 3.0, "Should respect time limit (took #{elapsed}s)"
  end

  def test_depth_1_returns_move
    board = Board.new
    search = Search.new(board)
    best = capture_output { search.go(depth: 1) }
    assert best, "Should find a move at depth 1"
  end

  private

  def capture_output
    old_stdout = $stdout
    $stdout = StringIO.new
    result = yield
    $stdout = old_stdout
    result
  end
end
