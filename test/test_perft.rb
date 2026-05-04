# frozen_string_literal: true

require_relative "test_helper"

class TestPerft < Minitest::Test
  include ChessEngine

  def perft(board, depth)
    return 1 if depth == 0

    nodes = 0
    moves = MoveGenerator.generate(board)

    moves.each do |move|
      next unless board.make_move_if_legal(move)
      nodes += perft(board, depth - 1)
      board.unmake_move(move)
    end

    nodes
  end

  # Starting position
  def test_perft_startpos_depth1
    board = Board.new
    assert_equal 20, perft(board, 1)
  end

  def test_perft_startpos_depth2
    board = Board.new
    assert_equal 400, perft(board, 2)
  end

  def test_perft_startpos_depth3
    board = Board.new
    assert_equal 8902, perft(board, 3)
  end

  def test_perft_startpos_depth4
    board = Board.new
    assert_equal 197_281, perft(board, 4)
  end

  # Kiwipete — extremely rich in special moves
  def test_perft_kiwipete_depth1
    board = Board.new("r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1")
    assert_equal 48, perft(board, 1)
  end

  def test_perft_kiwipete_depth2
    board = Board.new("r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1")
    assert_equal 2039, perft(board, 2)
  end

  def test_perft_kiwipete_depth3
    board = Board.new("r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1")
    assert_equal 97_862, perft(board, 3)
  end

  # Position 3 — en passant edge cases
  def test_perft_position3_depth1
    board = Board.new("8/2p5/3p4/KP5r/1R3p1k/8/4P1P1/8 w - - 0 1")
    assert_equal 14, perft(board, 1)
  end

  def test_perft_position3_depth2
    board = Board.new("8/2p5/3p4/KP5r/1R3p1k/8/4P1P1/8 w - - 0 1")
    assert_equal 191, perft(board, 2)
  end

  def test_perft_position3_depth3
    board = Board.new("8/2p5/3p4/KP5r/1R3p1k/8/4P1P1/8 w - - 0 1")
    assert_equal 2812, perft(board, 3)
  end

  def test_perft_position3_depth4
    board = Board.new("8/2p5/3p4/KP5r/1R3p1k/8/4P1P1/8 w - - 0 1")
    assert_equal 43_238, perft(board, 4)
  end

  # Position 4 — promotions and castling
  def test_perft_position4_depth1
    board = Board.new("r3k2r/Pppp1ppp/1b3nbN/nP6/BBP1P3/q4N2/Pp1P2PP/R2Q1RK1 w kq - 0 1")
    assert_equal 6, perft(board, 1)
  end

  def test_perft_position4_depth2
    board = Board.new("r3k2r/Pppp1ppp/1b3nbN/nP6/BBP1P3/q4N2/Pp1P2PP/R2Q1RK1 w kq - 0 1")
    assert_equal 264, perft(board, 2)
  end

  def test_perft_position4_depth3
    board = Board.new("r3k2r/Pppp1ppp/1b3nbN/nP6/BBP1P3/q4N2/Pp1P2PP/R2Q1RK1 w kq - 0 1")
    assert_equal 9467, perft(board, 3)
  end

  # Position 5
  def test_perft_position5_depth1
    board = Board.new("rnbq1k1r/pp1Pbppp/2p5/8/2B5/8/PPP1NnPP/RNBQK2R w KQ - 1 8")
    assert_equal 44, perft(board, 1)
  end

  def test_perft_position5_depth2
    board = Board.new("rnbq1k1r/pp1Pbppp/2p5/8/2B5/8/PPP1NnPP/RNBQK2R w KQ - 1 8")
    assert_equal 1486, perft(board, 2)
  end

  def test_perft_position5_depth3
    board = Board.new("rnbq1k1r/pp1Pbppp/2p5/8/2B5/8/PPP1NnPP/RNBQK2R w KQ - 1 8")
    assert_equal 62_379, perft(board, 3)
  end
end
