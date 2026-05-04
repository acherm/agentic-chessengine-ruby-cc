# frozen_string_literal: true

require_relative "test_helper"

class TestEvaluation < Minitest::Test
  include ChessEngine

  def test_starting_position_roughly_equal
    board = Board.new
    score = Evaluation.evaluate(board)
    # Should be close to 0 (just tempo bonus)
    assert score.abs <= 20, "Starting position should be roughly equal, got #{score}"
  end

  def test_material_advantage
    # White up a queen
    board = Board.new("rnb1kbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1")
    score = Evaluation.evaluate(board)
    assert score > 800, "White should be winning with extra queen, got #{score}"
  end

  def test_symmetry
    # Symmetric position should be roughly equal regardless of side
    board = Board.new
    w_score = Evaluation.evaluate(board)

    board2 = Board.new("rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR b KQkq - 0 1")
    b_score = Evaluation.evaluate(board2)

    # Both should be small positive (tempo bonus for side to move)
    assert (w_score - b_score).abs <= 1, "Symmetric evals should be close"
  end
end
