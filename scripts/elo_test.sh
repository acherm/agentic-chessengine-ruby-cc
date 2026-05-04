#!/bin/bash
# Elo testing with cutechess-cli
# Requires: cutechess-cli, stockfish
# Usage: ./scripts/elo_test.sh [elo_level] [num_games]

ELO=${1:-1200}
GAMES=${2:-100}
ENGINE_DIR="$(cd "$(dirname "$0")/.." && pwd)"

echo "Testing RubyChess against Stockfish at Elo $ELO ($GAMES games)"
echo "Engine: $ENGINE_DIR/bin/ruby-chess"

cutechess-cli \
  -engine name=RubyChess cmd="ruby $ENGINE_DIR/bin/ruby-chess" \
  -engine name="Stockfish-$ELO" cmd=stockfish \
    option.UCI_LimitStrength=true \
    "option.UCI_Elo=$ELO" \
  -each proto=uci tc=10+0.1 \
  -rounds "$GAMES" \
  -pgnout "$ENGINE_DIR/results_vs_sf_$ELO.pgn" \
  -concurrency 1 \
  -ratinginterval 10 \
  -recover
