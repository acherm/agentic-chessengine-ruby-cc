# frozen_string_literal: true

module ChessEngine
  class Move
    attr_reader :from, :to, :piece, :captured, :flag

    def initialize(from, to, piece, captured = EMPTY, flag = FLAG_NONE)
      @from = from
      @to = to
      @piece = piece
      @captured = captured
      @flag = flag
    end

    def promotion?
      @flag >= FLAG_PROMO_N
    end

    def promotion_piece
      case @flag
      when FLAG_PROMO_N then KNIGHT
      when FLAG_PROMO_B then BISHOP
      when FLAG_PROMO_R then ROOK
      when FLAG_PROMO_Q then QUEEN
      else nil
      end
    end

    def castle?
      @flag == FLAG_CASTLE_K || @flag == FLAG_CASTLE_Q
    end

    def ep?
      @flag == FLAG_EP
    end

    def capture?
      @captured != EMPTY
    end

    def to_uci
      s = ChessEngine.sq_to_algebraic(@from) + ChessEngine.sq_to_algebraic(@to)
      if promotion?
        promo_char = case @flag
                     when FLAG_PROMO_N then 'n'
                     when FLAG_PROMO_B then 'b'
                     when FLAG_PROMO_R then 'r'
                     when FLAG_PROMO_Q then 'q'
                     end
        s += promo_char
      end
      s
    end

    def ==(other)
      other.is_a?(Move) &&
        @from == other.from && @to == other.to && @flag == other.flag
    end

    def eql?(other)
      self == other
    end

    def hash
      (@from << 16) | (@to << 8) | @flag
    end

    def to_s
      to_uci
    end
  end
end
