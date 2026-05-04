# frozen_string_literal: true

module ChessEngine
  class UCI
    def initialize
      $stdout.sync = true
      @board = Board.new
      @tt = TranspositionTable.new
      @search = nil
    end

    def run
      loop do
        line = $stdin.gets
        break unless line
        line.strip!
        next if line.empty?
        handle_command(line)
      end
    end

    private

    def handle_command(line)
      tokens = line.split
      cmd = tokens[0]

      case cmd
      when "uci"
        puts "id name RubyChess 1.0"
        puts "id author Claude"
        puts "option name Hash type spin default 64 min 1 max 1024"
        puts "uciok"

      when "isready"
        puts "readyok"

      when "ucinewgame"
        @tt.clear
        @board = Board.new

      when "setoption"
        # Handle options silently

      when "position"
        parse_position(tokens)

      when "go"
        parse_go(tokens)

      when "stop"
        @search&.stop!

      when "quit"
        @search&.stop!
        exit

      when "d"
        @board.display
      end
    end

    def parse_position(tokens)
      idx = 1

      if tokens[idx] == "startpos"
        @board = Board.new
        idx = 2
      elsif tokens[idx] == "fen"
        fen_parts = tokens[idx + 1, 6]
        fen = fen_parts.join(' ')
        @board = Board.new(fen)
        idx += 1 + fen_parts.length
      end

      if tokens[idx] == "moves"
        (idx + 1...tokens.length).each do |i|
          move = @board.find_move_from_uci(tokens[i])
          if move
            @board.make_move(move)
          end
        end
      end
    end

    def parse_go(tokens)
      params = {}
      i = 1
      while i < tokens.length
        case tokens[i]
        when "wtime"    then params[:wtime]    = tokens[i + 1].to_i; i += 2
        when "btime"    then params[:btime]    = tokens[i + 1].to_i; i += 2
        when "winc"     then params[:winc]     = tokens[i + 1].to_i; i += 2
        when "binc"     then params[:binc]     = tokens[i + 1].to_i; i += 2
        when "movetime" then params[:movetime] = tokens[i + 1].to_i; i += 2
        when "depth"    then params[:depth]    = tokens[i + 1].to_i; i += 2
        when "infinite" then params[:infinite] = true; i += 1
        when "nodes"    then params[:nodes]    = tokens[i + 1].to_i; i += 2
        else i += 1
        end
      end

      @tt.new_search
      @search = Search.new(@board, @tt, uci_mode: true)
      best = @search.go(**params)

      if best
        puts "bestmove #{best.to_uci}"
      else
        # Fallback: pick first legal move
        moves = MoveGenerator.generate_legal(@board)
        if moves.any?
          puts "bestmove #{moves.first.to_uci}"
        else
          puts "bestmove 0000"
        end
      end
    end
  end
end
