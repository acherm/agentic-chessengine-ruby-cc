#!/usr/bin/env ruby
# frozen_string_literal: true

# Standalone perft runner
# Usage: ruby scripts/perft.rb [depth] [fen]

require_relative "../lib/chess_engine"

def perft(board, depth)
  return 1 if depth == 0

  nodes = 0
  moves = ChessEngine::MoveGenerator.generate(board)

  moves.each do |move|
    next unless board.make_move_if_legal(move)
    nodes += perft(board, depth - 1)
    board.unmake_move(move)
  end

  nodes
end

def divide(board, depth)
  total = 0
  moves = ChessEngine::MoveGenerator.generate(board)

  results = []
  moves.each do |move|
    next unless board.make_move_if_legal(move)
    count = perft(board, depth - 1)
    results << [move.to_uci, count]
    total += count
    board.unmake_move(move)
  end

  results.sort_by(&:first).each do |uci, count|
    puts "#{uci}: #{count}"
  end
  puts
  puts "Total: #{total}"
  total
end

depth = (ARGV[0] || 4).to_i
fen = ARGV[1] || ChessEngine::START_FEN

board = ChessEngine::Board.new(fen)
puts "Position: #{fen}"
puts "Depth: #{depth}"
puts

start = Time.now
divide(board, depth)
elapsed = Time.now - start
puts "Time: #{elapsed.round(3)}s"
