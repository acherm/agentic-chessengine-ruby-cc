# frozen_string_literal: true

module ChessEngine
  class TranspositionTable
    EXACT = 0
    LOWER = 1  # Beta cutoff (fail-high)
    UPPER = 2  # Alpha not raised (fail-low)

    Entry = Struct.new(:key, :depth, :score, :flag, :best_move, :age)

    def initialize(size_mb = 64)
      @size = (size_mb * 1024 * 1024) / 48  # ~48 bytes per entry estimate
      @table = Array.new(@size)
      @age = 0
    end

    def probe(key)
      index = key % @size
      entry = @table[index]
      return entry if entry && entry.key == key
      nil
    end

    def store(key, depth, score, flag, best_move)
      index = key % @size
      existing = @table[index]

      # Replace if: empty, same position, deeper, or older generation
      if existing.nil? || existing.key == key || depth >= existing.depth || existing.age != @age
        @table[index] = Entry.new(key, depth, score, flag, best_move, @age)
      end
    end

    def new_search
      @age += 1
    end

    def clear
      @table.fill(nil)
      @age = 0
    end
  end
end
