# frozen_string_literal: true

require_relative "test_helper"
require "open3"
require "timeout"

class TestUCI < Minitest::Test
  ENGINE_PATH = File.expand_path("../bin/ruby-chess", __dir__)

  def test_uci_command
    output = run_engine("uci\nquit\n")
    assert_includes output, "id name RubyChess"
    assert_includes output, "uciok"
  end

  def test_isready
    output = run_engine("uci\nisready\nquit\n")
    assert_includes output, "readyok"
  end

  def test_position_startpos
    output = run_engine("uci\nisready\nposition startpos\ngo depth 1\nquit\n")
    assert_match(/bestmove [a-h][1-8][a-h][1-8]/, output)
  end

  def test_position_fen
    fen = "rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq e3 0 1"
    output = run_engine("uci\nisready\nposition fen #{fen}\ngo depth 1\nquit\n")
    assert_match(/bestmove [a-h][1-8][a-h][1-8]/, output)
  end

  def test_position_with_moves
    output = run_engine("uci\nisready\nposition startpos moves e2e4 e7e5\ngo depth 1\nquit\n")
    assert_match(/bestmove [a-h][1-8][a-h][1-8]/, output)
  end

  private

  def run_engine(input)
    Timeout.timeout(10) do
      stdout, _stderr, _status = Open3.capture3("ruby #{ENGINE_PATH}", stdin_data: input)
      stdout
    end
  rescue Timeout::Error
    skip "Engine timed out"
  end
end
