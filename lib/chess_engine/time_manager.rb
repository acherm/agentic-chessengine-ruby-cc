# frozen_string_literal: true

module ChessEngine
  class TimeManager
    attr_reader :stop_time, :hard_stop_time, :infinite

    def initialize
      @stop_time = nil
      @hard_stop_time = nil
      @infinite = false
      @max_depth = 100
    end

    def start(wtime: nil, btime: nil, winc: nil, binc: nil, movetime: nil,
              depth: nil, infinite: false, side:)
      @infinite = infinite
      @max_depth = depth || 100

      if infinite
        @stop_time = nil
        @hard_stop_time = nil
        return
      end

      if movetime
        @stop_time = Time.now + (movetime / 1000.0)
        @hard_stop_time = @stop_time
        return
      end

      if depth
        @stop_time = nil
        @hard_stop_time = nil
        return
      end

      # Normal time control
      remaining = side == WHITE ? (wtime || 60000) : (btime || 60000)
      increment = side == WHITE ? (winc || 0) : (binc || 0)

      # More conservative time allocation
      # Use less base time, rely more on increment
      if remaining < 1000
        # Very low time: use minimal time
        soft_ms = [remaining / 10.0, 50].max
        hard_ms = [remaining / 4.0, 100].max
      elsif remaining < 5000
        # Low time
        soft_ms = remaining / 18.0 + increment * 0.6
        hard_ms = remaining / 4.0
      else
        # Normal time: allocate more for deeper search
        soft_ms = remaining / 25.0 + increment * 0.75
        hard_ms = remaining / 4.0
      end

      # Safety margin
      buffer = [remaining * 0.05, 100].max
      soft_ms = [soft_ms, remaining - buffer].min
      hard_ms = [hard_ms, remaining - buffer].min
      soft_ms = [soft_ms, 10].max
      hard_ms = [hard_ms, soft_ms].max

      @stop_time = Time.now + (soft_ms / 1000.0)
      @hard_stop_time = Time.now + (hard_ms / 1000.0)
    end

    def max_depth
      @max_depth
    end

    def time_up?
      return false if @infinite
      return false if @stop_time.nil?
      Time.now >= @stop_time
    end

    def hard_time_up?
      return false if @infinite
      return false if @hard_stop_time.nil?
      Time.now >= @hard_stop_time
    end
  end
end
