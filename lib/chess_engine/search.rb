# frozen_string_literal: true

module ChessEngine
  class Search
    attr_reader :nodes, :best_move

    CHECK_INTERVAL = 2048

    # LMP move count thresholds by depth
    LMP_THRESHOLD = [0, 5, 8, 12, 18, 25].freeze

    def initialize(board, tt = nil, uci_mode: false)
      @board = board
      @tt = tt || TranspositionTable.new
      @time_manager = TimeManager.new
      @nodes = 0
      @best_move = nil
      @stop = false
      @uci_mode = uci_mode
      @killers = Array.new(100) { [nil, nil] }
      @history = Array.new(15) { Array.new(128, 0) }
      @countermove = Array.new(15) { Array.new(128) }
      @eval_stack = Array.new(100, -INFINITY)
      @current_move = Array.new(100)
    end

    def go(wtime: nil, btime: nil, winc: nil, binc: nil, movetime: nil,
           depth: nil, infinite: false, **_opts)
      @time_manager.start(
        wtime: wtime, btime: btime, winc: winc, binc: binc,
        movetime: movetime, depth: depth, infinite: infinite,
        side: @board.side
      )
      @nodes = 0
      @stop = false
      @best_move = nil
      @search_start_time = Time.now
      prev_score = 0

      max_depth = @time_manager.max_depth

      # Age history table
      15.times do |p|
        128.times do |s|
          v = @history[p][s]
          @history[p][s] = v > 0 ? v >> 2 : -((-v) >> 2)
        end
      end

      # Iterative deepening
      1.upto(max_depth) do |d|
        # Aspiration windows
        if d >= 5
          window = 25
          alpha = prev_score - window
          beta = prev_score + window

          score = negamax(d, 0, alpha, beta, true)

          if !@stop && score <= alpha
            score = negamax(d, 0, -INFINITY, beta, true)
          elsif !@stop && score >= beta
            score = negamax(d, 0, alpha, INFINITY, true)
          end

          if !@stop && (score <= alpha || score >= beta)
            score = negamax(d, 0, -INFINITY, INFINITY, true)
          end
        else
          score = negamax(d, 0, -INFINITY, INFINITY, true)
        end

        break if @stop

        prev_score = score

        pv = extract_pv(d)
        @best_move = pv.first if pv.first

        elapsed = [(Time.now - @search_start_time), 0.001].max
        nps = (@nodes / elapsed).to_i

        score_str = if score.abs > MATE_SCORE - 200
                      mate_in = (MATE_SCORE - score.abs + 1) / 2
                      mate_in = -mate_in if score < 0
                      "mate #{mate_in}"
                    else
                      "cp #{score}"
                    end

        $stdout.puts "info depth #{d} score #{score_str} nodes #{@nodes} nps #{nps} time #{(elapsed * 1000).to_i} pv #{pv.map(&:to_uci).join(' ')}"
        $stdout.flush

        break if @time_manager.time_up?
        break if score.abs > MATE_SCORE - 200
      end

      @best_move
    end

    def stop!
      @stop = true
    end

    private

    def negamax(depth, ply, alpha, beta, is_pv)
      if (@nodes & (CHECK_INTERVAL - 1)) == 0 && @nodes > 0
        if @time_manager.hard_time_up? || check_stop_command
          @stop = true
          return 0
        end
      end

      return 0 if @stop

      # Draw detection
      if ply > 0
        return 0 if @board.halfmove >= 100
        return 0 if @board.repetition?

        # Mate distance pruning
        mate_val = MATE_SCORE - ply
        alpha = alpha > -mate_val ? alpha : -mate_val
        beta = beta < mate_val ? beta : mate_val
        return alpha if alpha >= beta
      end

      alpha_orig = alpha

      # TT probe
      tt_entry = @tt.probe(@board.hash_key)
      tt_move = nil
      if tt_entry
        tt_move = tt_entry.best_move
        if tt_entry.depth >= depth && !is_pv
          case tt_entry.flag
          when TranspositionTable::EXACT
            return tt_entry.score
          when TranspositionTable::LOWER
            alpha = alpha > tt_entry.score ? alpha : tt_entry.score
          when TranspositionTable::UPPER
            beta = beta < tt_entry.score ? beta : tt_entry.score
          end
          return tt_entry.score if alpha >= beta
        end
      end

      if depth <= 0
        return quiescence(ply, alpha, beta)
      end

      @nodes += 1

      in_check = @board.in_check?

      # Check extension
      depth += 1 if in_check

      # Compute static eval for pruning and improving heuristic
      static_eval = nil
      if !in_check && ply > 0
        static_eval = Evaluation.evaluate(@board)
        @eval_stack[ply] = static_eval
      else
        @eval_stack[ply] = -INFINITY
      end

      # Improving heuristic: is our position getting better?
      improving = !in_check && ply >= 2 &&
                  @eval_stack[ply] > @eval_stack[ply - 2] &&
                  @eval_stack[ply] > -INFINITY + 1

      # Razoring: at low depths, if static eval is far below alpha, drop to qsearch
      if !in_check && !is_pv && depth <= 2 && ply > 0
        margin = 125 * depth
        if static_eval + margin <= alpha
          score = quiescence(ply, alpha, beta)
          return score if score <= alpha
        end
      end

      # Null move pruning
      if !in_check && !is_pv && depth >= 3 && ply > 0 && has_non_pawn_material?
        if static_eval >= beta
          @board.make_null_move
          r = 2 + depth / 4
          r += 1 if static_eval - beta > 200
          @current_move[ply] = nil
          score = -negamax(depth - 1 - r, ply + 1, -beta, -beta + 1, false)
          @board.unmake_null_move

          if score >= beta && !@stop
            return score >= MATE_SCORE - 200 ? beta : score
          end
        end
      end

      # Reverse futility pruning
      if !in_check && !is_pv && depth <= 3 && ply > 0
        margin = improving ? 150 * depth : 120 * depth
        return static_eval if static_eval - margin >= beta
      end

      # Internal Iterative Deepening (PV nodes only to save NPS)
      if !tt_move && is_pv && depth >= 4
        negamax(depth - 2, ply, alpha, beta, true)
        tt_entry = @tt.probe(@board.hash_key)
        tt_move = tt_entry&.best_move
      end

      moves = MoveGenerator.generate(@board)
      prev_move = ply > 0 ? @current_move[ply - 1] : nil
      order_moves(moves, ply, tt_move, prev_move)

      best_score = -INFINITY
      best_move = nil
      legal_count = 0
      quiet_count = 0
      tried_quiets = []

      moves.each do |move|
        is_capture = move.capture?
        is_promo = move.promotion?
        is_tactical = is_capture || is_promo

        # Late Move Pruning: skip late quiet moves at shallow depths
        if !is_pv && !in_check && !is_tactical && depth <= 5 && quiet_count > 0
          lmp_limit = LMP_THRESHOLD[depth] || 25
          lmp_limit += 3 if improving
          next if quiet_count >= lmp_limit
        end

        # SEE pruning in main search: skip losing captures at low depths
        if !is_pv && !in_check && is_capture && !is_promo && depth <= 3 && legal_count > 0
          attacker_val = PIECE_VALUES[ChessEngine.piece_type(move.piece)] || 0
          captured_val = PIECE_VALUES[ChessEngine.piece_type(move.captured)] || 0
          if attacker_val > captured_val
            next if Attack.see(@board, move) < 0
          end
        end

        next unless @board.make_move_if_legal(move)
        legal_count += 1
        quiet_count += 1 unless is_tactical

        gives_check = @board.in_check?

        # Futility pruning
        if !is_pv && !in_check && !gives_check && !is_tactical &&
           depth <= 3 && legal_count > 1
          futility_margin = improving ? (100 + 200 * depth) : (100 + 150 * depth)
          if static_eval + futility_margin <= alpha
            @board.unmake_move(move)
            tried_quiets << move unless is_tactical
            next
          end
        end

        # Record current move for countermove tracking
        @current_move[ply] = move

        # PVS + LMR
        if legal_count == 1
          score = -negamax(depth - 1, ply + 1, -beta, -alpha, is_pv)
        else
          # Late move reductions
          reduction = 0
          if legal_count >= 3 && depth >= 3 && !in_check &&
             !is_tactical && !gives_check
            # Log-based reduction
            reduction = (Math.log(depth) * Math.log(legal_count) / 2.5).to_i
            reduction = 1 if reduction < 1
            # Reduce less for killers
            if @killers[ply][0] == move || @killers[ply][1] == move
              reduction -= 1
            end
            # Reduce less for countermoves
            if prev_move && @countermove[prev_move.piece] && @countermove[prev_move.piece][prev_move.to] == move
              reduction -= 1
            end
            # Reduce more when not improving (only at sufficient depth/count)
            reduction += 1 if !improving && depth >= 5 && legal_count >= 6
            # Reduce less for high history
            h = @history[move.piece][move.to]
            reduction -= 1 if h > 5000
            # Clamp
            reduction = 0 if reduction < 0
            reduction = depth - 2 if reduction > depth - 2
          end

          # Null-window search (possibly reduced)
          score = -negamax(depth - 1 - reduction, ply + 1, -alpha - 1, -alpha, false)

          # Re-search at full depth if reduced search beat alpha
          if reduction > 0 && score > alpha
            score = -negamax(depth - 1, ply + 1, -alpha - 1, -alpha, false)
          end

          # PVS re-search with full window
          if score > alpha && score < beta
            score = -negamax(depth - 1, ply + 1, -beta, -alpha, true)
          end
        end

        @board.unmake_move(move)

        return 0 if @stop

        if score > best_score
          best_score = score
          best_move = move
        end

        if score > alpha
          alpha = score
          if score >= beta
            if !is_capture
              # History bonus for cutoff move
              bonus = depth * depth
              @history[move.piece][move.to] += bonus
              v = @history[move.piece][move.to]
              @history[move.piece][move.to] = 10000 if v > 10000

              # History penalty for tried quiet moves that didn't cut
              penalty = depth
              tried_quiets.each do |m|
                @history[m.piece][m.to] -= penalty
                v = @history[m.piece][m.to]
                @history[m.piece][m.to] = -10000 if v < -10000
              end

              # Killer moves
              @killers[ply][1] = @killers[ply][0]
              @killers[ply][0] = move

              # Countermove
              if prev_move
                @countermove[prev_move.piece] ||= Array.new(128)
                @countermove[prev_move.piece][prev_move.to] = move
              end
            end
            break
          end
        end

        # Track tried quiet moves (only non-cutoff moves)
        tried_quiets << move unless is_tactical
      end

      if legal_count == 0
        return in_check ? -MATE_SCORE + ply : 0
      end

      flag = if best_score <= alpha_orig
               TranspositionTable::UPPER
             elsif best_score >= beta
               TranspositionTable::LOWER
             else
               TranspositionTable::EXACT
             end
      @tt.store(@board.hash_key, depth, best_score, flag, best_move)

      best_score
    end

    def quiescence(ply, alpha, beta)
      @nodes += 1

      if (@nodes & (CHECK_INTERVAL - 1)) == 0
        if @time_manager.hard_time_up?
          @stop = true
          return 0
        end
      end

      in_check = @board.in_check?

      if in_check
        stand_pat = -INFINITY
      else
        stand_pat = Evaluation.evaluate(@board)
        return stand_pat if stand_pat >= beta
        return alpha if stand_pat + 975 < alpha # Delta pruning
        alpha = stand_pat if stand_pat > alpha
      end

      if in_check
        moves = MoveGenerator.generate(@board)
      else
        moves = MoveGenerator.generate(@board, captures_only: true)
      end

      order_moves_qsearch(moves)
      legal_count = 0

      moves.each do |move|
        if !in_check && move.capture?
          captured_val = PIECE_VALUES[ChessEngine.piece_type(move.captured)] || 0

          # Delta pruning per move
          if stand_pat + captured_val + 200 < alpha
            next unless move.promotion?
          end

          # SEE pruning: skip losing captures
          attacker_val = PIECE_VALUES[ChessEngine.piece_type(move.piece)] || 0
          if attacker_val > captured_val
            next if Attack.see(@board, move) < 0
          end
        end

        next unless @board.make_move_if_legal(move)
        legal_count += 1

        score = -quiescence(ply + 1, -beta, -alpha)
        @board.unmake_move(move)

        return 0 if @stop

        if score > alpha
          alpha = score
          return alpha if score >= beta
        end
      end

      if in_check && legal_count == 0
        return -MATE_SCORE + ply
      end

      alpha
    end

    def order_moves(moves, ply, tt_move, prev_move)
      cm = nil
      if prev_move
        cm_arr = @countermove[prev_move.piece]
        cm = cm_arr[prev_move.to] if cm_arr
      end

      moves.sort_by! do |move|
        score = 0

        if tt_move && move == tt_move
          score = 2_000_000
        elsif move.capture?
          victim_val = PIECE_VALUES[ChessEngine.piece_type(move.captured)] || 0
          attacker_val = PIECE_VALUES[ChessEngine.piece_type(move.piece)] || 0
          if victim_val >= attacker_val
            score = 1_000_000 + victim_val * 10 - attacker_val
          else
            # Potentially losing captures: below killers but above most history
            score = 200_000 + victim_val * 10 - attacker_val
          end
        elsif move.promotion?
          score = move.flag == FLAG_PROMO_Q ? 950_000 : 200_000
        elsif @killers[ply][0] == move
          score = 900_000
        elsif @killers[ply][1] == move
          score = 800_000
        elsif cm && cm == move
          score = 700_000
        else
          score = @history[move.piece][move.to]
        end

        -score
      end
    end

    def order_moves_qsearch(moves)
      moves.sort_by! do |move|
        if move.capture?
          victim_val = PIECE_VALUES[ChessEngine.piece_type(move.captured)] || 0
          attacker_val = PIECE_VALUES[ChessEngine.piece_type(move.piece)] || 0
          -(victim_val * 10 - attacker_val)
        elsif move.promotion?
          move.flag == FLAG_PROMO_Q ? -9000 : -1000
        else
          0
        end
      end
    end

    def extract_pv(max_depth)
      pv = []
      seen = {}
      depth = max_depth
      while depth > 0
        entry = @tt.probe(@board.hash_key)
        break unless entry && entry.best_move
        break if seen[@board.hash_key]
        seen[@board.hash_key] = true
        move = entry.best_move
        break unless @board.make_move_if_legal(move)
        pv << move
        depth -= 1
      end
      pv.length.times { |i| @board.unmake_move(pv[pv.length - 1 - i]) }
      pv
    end

    def has_non_pawn_material?
      @board.phase > 0
    end

    def check_stop_command
      return false unless @uci_mode
      return false unless $stdin
      begin
        if IO.select([$stdin], nil, nil, 0)
          line = $stdin.gets
          if line
            line.strip!
            if line == "stop" || line == "quit"
              @stop = true
              return true
            end
          end
        end
      rescue
        # Ignore IO errors
      end
      false
    end
  end
end
