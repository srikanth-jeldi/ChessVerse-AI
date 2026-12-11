package com.epitomehub.chessverse.online;

import com.epitomehub.chessverse.auth.AuthenticatedPlayer;
import com.epitomehub.chessverse.economy.EconomyService;
import com.github.bhlangonijr.chesslib.Board;
import com.github.bhlangonijr.chesslib.Side;
import com.github.bhlangonijr.chesslib.Square;
import com.github.bhlangonijr.chesslib.move.Move;
import java.security.SecureRandom;
import java.time.Instant;
import java.time.Duration;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.transaction.annotation.Transactional;

@Service
public class OnlineMatchService {
    private static final char[] CODE_ALPHABET = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789".toCharArray();
    private static final Duration RANDOM_QUEUE_LEASE = Duration.ofSeconds(8);
    // Mobile radios and app lifecycle transitions can take several seconds to
    // restore the websocket. Give a temporarily interrupted player a full
    // minute to reconnect before awarding the game to the opponent.
    // 30-second reconnect window plus a final 15-second network allowance.
    static final Duration DISCONNECT_GRACE = Duration.ofSeconds(45);
    static final Duration TOURNAMENT_CHECK_IN = Duration.ofSeconds(30);
    static final Duration TOURNAMENT_ATTENDANCE_WINDOW = TOURNAMENT_CHECK_IN.plusSeconds(30);
    static final Duration TOURNAMENT_RECONNECT_GRACE = Duration.ofMinutes(2);
    static final Duration TOURNAMENT_ROUND_LIMIT = Duration.ofMinutes(15);

    private final OnlineMatchRepository matches;
    private final OnlineRatingService ratings;
    private final FairPlayService fairPlay;
    private final TournamentService tournaments;
    private final EconomyService economy;
    private final SecureRandom random = new SecureRandom();

    @Autowired
    public OnlineMatchService(
            OnlineMatchRepository matches, OnlineRatingService ratings, FairPlayService fairPlay,
            TournamentService tournaments, EconomyService economy) {
        this.matches = matches;
        this.ratings = ratings;
        this.fairPlay = fairPlay;
        this.tournaments = tournaments;
        this.economy = economy;
    }

    OnlineMatchService(OnlineMatchRepository matches, OnlineRatingService ratings) {
        this(matches, ratings, null, null, null);
    }

    @Transactional
    public OnlineDtos.MatchDto createRoom(AuthenticatedPlayer player) {
        return createRoom(player, 10);
    }

    @Transactional
    public OnlineDtos.MatchDto createRoom(AuthenticatedPlayer player, int timeControlMinutes) {
        OnlineMatch current = current(player.id());
        if (current != null) {
            return OnlineDtos.MatchDto.from(current, player.id());
        }
        int minutes = switch (timeControlMinutes) { case 3, 5, 10, 15 -> timeControlMinutes; default -> 10; };
        LeaderboardDtos.PlayerRatingDto profile = ratings.profile(player);
        OnlineDtos.QueueRequest settings = new OnlineDtos.QueueRequest(minutes, "WORLDWIDE", 0, 100);
        return OnlineDtos.MatchDto.from(createWaiting(player, false, settings, profile), player.id());
    }

    @Transactional
    public OnlineDtos.MatchDto createChallengeRoom(
            AuthenticatedPlayer player, int timeControlMinutes) {
        OnlineMatch current = current(player.id());
        if (current != null && current.status == OnlineMatchStatus.ACTIVE) {
            throw new OnlineMatchException(
                    HttpStatus.CONFLICT, "Finish your active match before sending a new challenge.");
        }
        if (current != null) {
            current.status = OnlineMatchStatus.CANCELLED;
            current.updatedAt = Instant.now();
            refundWaitingReservation(current);
            matches.save(current);
        }
        int minutes = switch (timeControlMinutes) {
            case 3, 5, 10, 15 -> timeControlMinutes;
            default -> 10;
        };
        LeaderboardDtos.PlayerRatingDto profile = ratings.profile(player);
        OnlineDtos.QueueRequest settings =
                new OnlineDtos.QueueRequest(minutes, "WORLDWIDE", 0, 100);
        return OnlineDtos.MatchDto.from(
                createWaiting(player, false, settings, profile), player.id());
    }

    @Transactional
    public OnlineDtos.MatchDto randomMatch(AuthenticatedPlayer player) {
        return randomMatch(player, new OnlineDtos.QueueRequest(10, "WORLDWIDE", 0, 100));
    }

    @Transactional
    public OnlineDtos.MatchDto randomMatch(
            AuthenticatedPlayer player, OnlineDtos.QueueRequest preferences) {
        OnlineMatch current = current(player.id());
        if (current != null) {
            if (current.status == OnlineMatchStatus.WAITING && current.randomQueue) {
                current.updatedAt = Instant.now();
                current = matches.save(current);
            }
            return OnlineDtos.MatchDto.from(current, player.id());
        }
        LeaderboardDtos.PlayerRatingDto profile = ratings.profile(player);
        Instant now = Instant.now();
        OnlineMatch opponent = matches
                .lockOldestRandomOpponent(
                        player.id(),
                        now.minus(RANDOM_QUEUE_LEASE),
                        preferences.timeControlMinutes(),
                        preferences.entryCoins(),
                        preferences.region(),
                        profile.country(),
                        profile.rating(),
                        preferences.ratingRange(),
                        preferences.connectionQuality())
                .orElse(null);
        if (opponent == null) {
            return OnlineDtos.MatchDto.from(
                    createWaiting(player, true, preferences, profile), player.id());
        }
        activate(opponent, player);
        return OnlineDtos.MatchDto.from(matches.save(opponent), player.id());
    }

    @Transactional(readOnly = true)
    public long waitingRandomPlayerCount() {
        return matches.countFreshRandomQueue(Instant.now().minus(RANDOM_QUEUE_LEASE));
    }

    @Transactional
    public OnlineDtos.MatchDto joinRoom(AuthenticatedPlayer player, String rawCode) {
        String code = rawCode.trim().toUpperCase(Locale.ROOT);
        OnlineMatch match = matches.findByRoomCodeIgnoreCase(code)
                .orElseThrow(() -> new OnlineMatchException(HttpStatus.NOT_FOUND, "Room code was not found."));
        if (match.status != OnlineMatchStatus.WAITING) {
            throw new OnlineMatchException(HttpStatus.CONFLICT, "That room is no longer waiting for a player.");
        }
        if (match.whitePlayerId.equals(player.id())) {
            throw new OnlineMatchException(HttpStatus.CONFLICT,
                    "This room belongs to your account. Ask your friend to join with a different account.");
        }
        OnlineMatch current = current(player.id());
        if (current != null && current.status == OnlineMatchStatus.ACTIVE) {
            throw new OnlineMatchException(HttpStatus.CONFLICT,
                    "Finish your active match before joining another room.");
        }
        if (current != null) {
            current.status = OnlineMatchStatus.CANCELLED;
            current.updatedAt = Instant.now();
            refundWaitingReservation(current);
            matches.save(current);
        }
        activate(match, player);
        return OnlineDtos.MatchDto.from(matches.save(match), player.id());
    }

    @Transactional
    public OnlineDtos.MatchDto get(AuthenticatedPlayer player, UUID matchId) {
        OnlineMatch match = requireParticipant(player.id(), matchId);
        Instant now = Instant.now();
        reconcileClock(match, now);
        reconcileExpiredDisconnect(match, now);
        if (match.status == OnlineMatchStatus.WAITING && match.randomQueue) {
            // Polling is the random-queue heartbeat. A browser/app that leaves
            // this screen stops refreshing and cannot be paired after lease
            // expiry, even if its cancel request was lost.
            match.updatedAt = now;
        }
        return OnlineDtos.MatchDto.from(matches.save(match), player.id());
    }

    @Transactional
    public OnlineDtos.MatchDto reconnect(AuthenticatedPlayer player) {
        OnlineMatch match = current(player.id());
        if (match == null) {
            throw new OnlineMatchException(HttpStatus.NOT_FOUND, "No unfinished online match was found.");
        }
        reconcileClock(match, Instant.now());
        return OnlineDtos.MatchDto.from(matches.save(match), player.id());
    }

    @Transactional(readOnly = true)
    public List<OnlineDtos.MatchDto> history(AuthenticatedPlayer player) {
        return matches.findRecentForPlayer(player.id()).stream()
                .map(match -> OnlineDtos.MatchDto.from(match, player.id()))
                .toList();
    }

    @Transactional(readOnly = true)
    public List<OnlineDtos.MatchDto> liveGames() {
        return matches.findTop20ByStatusOrderByUpdatedAtDesc(OnlineMatchStatus.ACTIVE)
                .stream().map(OnlineDtos.MatchDto::spectator).toList();
    }

    @Transactional
    public OnlineDtos.MatchDto spectate(UUID matchId) {
        OnlineMatch match = matches.findById(matchId)
                .orElseThrow(() -> new OnlineMatchException(HttpStatus.NOT_FOUND, "Live game not found."));
        if (match.status != OnlineMatchStatus.ACTIVE && match.status != OnlineMatchStatus.FINISHED) {
            throw new OnlineMatchException(HttpStatus.CONFLICT, "This game is not available to watch.");
        }
        reconcileClock(match, Instant.now());
        return OnlineDtos.MatchDto.spectator(matches.save(match));
    }

    @Transactional
    public OnlineDtos.MatchDto cancelWaiting(AuthenticatedPlayer player, UUID matchId) {
        OnlineMatch match = requireParticipant(player.id(), matchId);
        if (match.status != OnlineMatchStatus.WAITING) {
            throw new OnlineMatchException(HttpStatus.CONFLICT, "An active match cannot be cancelled from the lobby.");
        }
        match.status = OnlineMatchStatus.CANCELLED;
        match.updatedAt = Instant.now();
        refundWaitingReservation(match);
        return OnlineDtos.MatchDto.from(matches.save(match), player.id());
    }

    @Transactional
    public OnlineDtos.MatchDto move(
            AuthenticatedPlayer player,
            UUID matchId,
            String rawUci,
            int expectedPly) {
        OnlineMatch match = requireParticipant(player.id(), matchId);
        reconcileClock(match, Instant.now());
        if (match.status != OnlineMatchStatus.ACTIVE) {
            throw new OnlineMatchException(HttpStatus.CONFLICT, "The match is not active.");
        }
        if (match.tournamentName != null && match.turnStartedAt == null) {
            throw new OnlineMatchException(HttpStatus.CONFLICT, "Waiting for both tournament players to enter the board.");
        }
        if (match.moves.size() != expectedPly) {
            recordFairPlay(player.id(), match.id, "STALE_MOVE_BURST", 1,
                    "Client submitted an outdated ply; reconnect or concurrent input may be responsible.");
            throw new OnlineMatchException(HttpStatus.CONFLICT, "The board changed. Sync the match and try again.");
        }
        String playerColor = match.whitePlayerId.equals(player.id()) ? "white" : "black";
        if (!match.activeColor.equals(playerColor)) {
            throw new OnlineMatchException(HttpStatus.CONFLICT, "Wait for your opponent to move.");
        }

        String uci = rawUci.toLowerCase(Locale.ROOT);
        Board board = new Board();
        board.loadFromFen(match.fen);
        Move move;
        try {
            Square from = Square.valueOf(uci.substring(0, 2).toUpperCase(Locale.ROOT));
            Square to = Square.valueOf(uci.substring(2, 4).toUpperCase(Locale.ROOT));
            move = uci.length() == 5
                    ? new Move(from, to, promotion(uci.charAt(4), board.getSideToMove()))
                    : new Move(from, to);
        } catch (RuntimeException exception) {
            throw new OnlineMatchException(HttpStatus.BAD_REQUEST, "Move is not valid UCI notation.");
        }
        if (!board.legalMoves().contains(move)) {
            recordFairPlay(player.id(), match.id, "ILLEGAL_MOVE_ATTEMPT", 2,
                    "Server rejected " + uci + " for the authoritative position.");
            throw new OnlineMatchException(HttpStatus.UNPROCESSABLE_ENTITY, "That move is not legal in this position.");
        }
        board.doMove(move);
        match.moves.add(uci);
        match.fen = board.getFen();
        match.activeColor = board.getSideToMove() == Side.WHITE ? "white" : "black";
        match.updatedAt = Instant.now();
        match.turnStartedAt = match.updatedAt;
        match.drawOfferedBy = null;
        if (board.isMated() || board.isStaleMate() || board.isDraw()) {
            if (board.isMated()) {
                finish(match, playerColor.equals("white") ? "1-0" : "0-1", "CHECKMATE");
            } else {
                finish(match, "1/2-1/2", board.isStaleMate() ? "STALEMATE" : "DRAW");
            }
        }
        return OnlineDtos.MatchDto.from(matches.save(match), player.id());
    }

    @Transactional
    void prepareForChallengeAcceptance(UUID playerId, UUID targetMatchId) {
        OnlineMatch current = current(playerId);
        if (current == null || current.id.equals(targetMatchId)) return;
        if (current.status == OnlineMatchStatus.ACTIVE) {
            throw new OnlineMatchException(
                    HttpStatus.CONFLICT, "Finish your active match before accepting this challenge.");
        }
        current.status = OnlineMatchStatus.CANCELLED;
        current.updatedAt = Instant.now();
        refundWaitingReservation(current);
        matches.save(current);
    }

    private void recordFairPlay(UUID playerId, UUID matchId, String type, int severity, String evidence) {
        if (fairPlay != null) fairPlay.record(playerId, matchId, type, severity, evidence);
    }

    @Transactional
    public OnlineDtos.MatchDto resign(AuthenticatedPlayer player, UUID matchId) {
        OnlineMatch match = requireActive(player.id(), matchId);
        reconcileClock(match, Instant.now());
        if (match.status != OnlineMatchStatus.ACTIVE) {
            return OnlineDtos.MatchDto.from(matches.save(match), player.id());
        }
        boolean whiteResigned = match.whitePlayerId.equals(player.id());
        finish(match, whiteResigned ? "0-1" : "1-0", "RESIGNATION");
        return OnlineDtos.MatchDto.from(matches.save(match), player.id());
    }

    @Transactional
    public OnlineDtos.MatchDto offerDraw(AuthenticatedPlayer player, UUID matchId) {
        OnlineMatch match = requireActive(player.id(), matchId);
        reconcileClock(match, Instant.now());
        if (match.status != OnlineMatchStatus.ACTIVE) {
            return OnlineDtos.MatchDto.from(matches.save(match), player.id());
        }
        if (match.drawOfferedBy != null) {
            String message = player.id().equals(match.drawOfferedBy)
                    ? "Your draw offer is already pending."
                    : "Answer your opponent's draw offer before making another offer.";
            throw new OnlineMatchException(HttpStatus.CONFLICT, message);
        }
        match.drawOfferedBy = player.id();
        match.updatedAt = Instant.now();
        return OnlineDtos.MatchDto.from(matches.save(match), player.id());
    }

    @Transactional
    public OnlineDtos.MatchDto respondDraw(
            AuthenticatedPlayer player, UUID matchId, boolean accept) {
        OnlineMatch match = requireActive(player.id(), matchId);
        reconcileClock(match, Instant.now());
        if (match.status != OnlineMatchStatus.ACTIVE) {
            return OnlineDtos.MatchDto.from(matches.save(match), player.id());
        }
        if (match.drawOfferedBy == null || player.id().equals(match.drawOfferedBy)) {
            throw new OnlineMatchException(HttpStatus.CONFLICT, "There is no opponent draw offer to answer.");
        }
        if (accept) {
            finish(match, "1/2-1/2", "DRAW_AGREEMENT");
        } else {
            match.drawOfferedBy = null;
            match.updatedAt = Instant.now();
        }
        return OnlineDtos.MatchDto.from(matches.save(match), player.id());
    }

    @Transactional
    public OnlineDtos.MatchDto requestRematch(AuthenticatedPlayer player, UUID matchId) {
        OnlineMatch previous = requireParticipant(player.id(), matchId);
        if (previous.tournamentName != null) throw new OnlineMatchException(HttpStatus.CONFLICT,
                "Return to the tournament for your next pairing.");
        if (previous.status != OnlineMatchStatus.FINISHED) {
            throw new OnlineMatchException(HttpStatus.CONFLICT, "Finish the current match before requesting a rematch.");
        }
        if (previous.rematchMatchId != null) {
            OnlineMatch rematch = matches.findById(previous.rematchMatchId)
                    .orElseThrow(() -> new OnlineMatchException(HttpStatus.NOT_FOUND, "Rematch was not found."));
            return OnlineDtos.MatchDto.from(rematch, player.id());
        }
        if (previous.rematchRequestedBy == null) {
            previous.rematchRequestedBy = player.id();
            previous.updatedAt = Instant.now();
            return OnlineDtos.MatchDto.from(matches.save(previous), player.id());
        }
        if (player.id().equals(previous.rematchRequestedBy)) {
            return OnlineDtos.MatchDto.from(previous, player.id());
        }

        OnlineMatch rematch = new OnlineMatch(
                UUID.randomUUID(),
                newRoomCode(),
                previous.blackPlayerId,
                previous.blackPlayerName,
                previous.blackPlayerPhotoUrl,
                false,
                previous.timeControlMinutes,
                previous.queueRegion,
                previous.queueCountry,
                previous.queueRating,
                previous.ratingRange,
                previous.queueConnectionQuality);
        rematch.blackPlayerId = previous.whitePlayerId;
        rematch.blackPlayerName = previous.whitePlayerName;
        rematch.blackPlayerPhotoUrl = previous.whitePlayerPhotoUrl;
        rematch.status = OnlineMatchStatus.ACTIVE;
        rematch.entryCoins = previous.entryCoins;
        if (rematch.entryCoins > 0) {
            economy.spend(rematch.whitePlayerId, "COINS", rematch.entryCoins,
                    "MATCH_ENTRY_RESERVED", "match:" + rematch.id + ":entry:" + rematch.whitePlayerId,
                    "Online rematch entry reserved");
            economy.spend(rematch.blackPlayerId, "COINS", rematch.entryCoins,
                    "MATCH_ENTRY_RESERVED", "match:" + rematch.id + ":entry:" + rematch.blackPlayerId,
                    "Online rematch entry reserved");
        }
        rematch.startedAt = Instant.now();
        rematch.turnStartedAt = rematch.startedAt;
        rematch.updatedAt = rematch.turnStartedAt;
        rematch = matches.save(rematch);
        previous.rematchMatchId = rematch.id;
        previous.updatedAt = Instant.now();
        matches.save(previous);
        return OnlineDtos.MatchDto.from(rematch, player.id());
    }

    @Transactional(readOnly = true)
    public boolean isParticipant(UUID playerId, UUID matchId) {
        return matches.findById(matchId).map(match -> match.contains(playerId)).orElse(false);
    }

    @Transactional
    public void markConnected(UUID matchId, UUID playerId) {
        OnlineMatch match = requireParticipant(playerId, matchId);
        if (match.status != OnlineMatchStatus.ACTIVE) return;
        if (reconcileExpiredDisconnect(match, Instant.now())) {
            matches.save(match);
            return;
        }
        if (match.whitePlayerId.equals(playerId)) {
            match.whiteDisconnectedAt = null;
        } else {
            match.blackDisconnectedAt = null;
        }
        match.updatedAt = Instant.now();
        if (match.tournamentName != null && match.turnStartedAt == null
                && match.whiteDisconnectedAt == null && match.blackDisconnectedAt == null) {
            match.startedAt = match.updatedAt;
            match.turnStartedAt = match.updatedAt;
        }
        matches.save(match);
    }

    @Transactional
    public void markDisconnected(UUID matchId, UUID playerId) {
        markDisconnected(matchId, playerId, Instant.now());
    }

    @Transactional
    public void markDisconnected(UUID matchId, UUID playerId, Instant disconnectedAt) {
        OnlineMatch match = requireParticipant(playerId, matchId);
        if (match.status != OnlineMatchStatus.ACTIVE) return;
        Instant now = Instant.now();
        reconcileClock(match, now);
        if (match.status != OnlineMatchStatus.ACTIVE) {
            matches.save(match);
            return;
        }
        if (match.whitePlayerId.equals(playerId)) {
            if (match.whiteDisconnectedAt == null) match.whiteDisconnectedAt = disconnectedAt;
        } else if (match.blackDisconnectedAt == null) {
            match.blackDisconnectedAt = disconnectedAt;
        }
        match.updatedAt = now;
        matches.save(match);
    }

    @Transactional
    public List<UUID> finishExpiredDisconnects() {
        Instant now = Instant.now();
        List<OnlineMatch> expired = matches.lockExpiredDisconnects(
                now.minus(DISCONNECT_GRACE), now.minus(TOURNAMENT_ATTENDANCE_WINDOW));
        List<UUID> finished = new ArrayList<>();
        for (OnlineMatch match : expired) {
            reconcileClock(match, now);
            if (!reconcileExpiredDisconnect(match, now)) continue;
            matches.save(match);
            finished.add(match.id);
        }
        return finished;
    }

    static Duration disconnectGrace(OnlineMatch match) {
        return match.tournamentName == null ? DISCONNECT_GRACE
                : match.turnStartedAt == null ? TOURNAMENT_ATTENDANCE_WINDOW : TOURNAMENT_RECONNECT_GRACE;
    }

    private boolean reconcileExpiredDisconnect(OnlineMatch match, Instant now) {
        if (match.status != OnlineMatchStatus.ACTIVE) return false;
        Duration grace = disconnectGrace(match);
        // The check-in deadline belongs to the pairing, not to a reconnect.
        Instant whiteAway = match.whiteDisconnectedAt;
        Instant blackAway = match.blackDisconnectedAt;
        if (match.tournamentName != null && match.turnStartedAt == null) {
            if (whiteAway != null) whiteAway = match.startedAt;
            if (blackAway != null) blackAway = match.startedAt;
        }
        boolean whiteExpired = whiteAway != null
                && !whiteAway.plus(grace).isAfter(now);
        boolean blackExpired = blackAway != null
                && !blackAway.plus(grace).isAfter(now);
        if (!whiteExpired && !blackExpired) return false;
        if (whiteExpired && blackExpired) {
            if (match.tournamentName != null) {
                // Neither player attended: both are eliminated and this
                // pairing contributes no winner to the next round.
                finish(match, "1/2-1/2", "TOURNAMENT_DOUBLE_FORFEIT");
            } else {
                finish(match, "1/2-1/2", "BOTH_DISCONNECTED");
            }
        } else if (whiteExpired) {
            finish(match, "0-1", "OPPONENT_LEFT");
        } else {
            finish(match, "1-0", "OPPONENT_LEFT");
        }
        return true;
    }

    @Transactional
    public List<UUID> finishExpiredTournamentRounds() {
        Instant now = Instant.now();
        List<OnlineMatch> expired = matches.lockExpiredTournamentRounds(
                now.minus(TOURNAMENT_ROUND_LIMIT));
        for (OnlineMatch match : expired) {
            reconcileClock(match, now);
            if (match.status != OnlineMatchStatus.ACTIVE) continue;
            // Tournament rounds must progress predictably. At the hard
            // deadline the player who preserved more clock advances; an exact
            // tie goes to the earlier-seeded white entrant.
            String result;
            int material = materialBalance(match.fen);
            if (match.whiteTimeMs == match.blackTimeMs && material == 0) {
                result = "1/2-1/2";
                finish(match, result, "TOURNAMENT_TIEBREAK_REQUIRED");
            } else {
                result = match.whiteTimeMs == match.blackTimeMs
                        ? (material > 0 ? "1-0" : "0-1")
                        : (match.blackTimeMs > match.whiteTimeMs ? "0-1" : "1-0");
                finish(match, result, "TOURNAMENT_ROUND_DEADLINE");
            }
            matches.save(match);
        }
        return expired.stream().map(match -> match.id).toList();
    }

    private int materialBalance(String fen) {
        if (fen == null || fen.isBlank()) return 0;
        String board = fen.split(" ")[0];
        int score = 0;
        for (int index = 0; index < board.length(); index++) {
            char piece = board.charAt(index);
            int value = switch (Character.toLowerCase(piece)) {
                case 'q' -> 9;
                case 'r' -> 5;
                case 'b', 'n' -> 3;
                case 'p' -> 1;
                default -> 0;
            };
            score += Character.isUpperCase(piece) ? value : -value;
        }
        return score;
    }

    private com.github.bhlangonijr.chesslib.Piece promotion(char code, Side side) {
        return switch (code) {
            case 'q' -> side == Side.WHITE
                    ? com.github.bhlangonijr.chesslib.Piece.WHITE_QUEEN
                    : com.github.bhlangonijr.chesslib.Piece.BLACK_QUEEN;
            case 'r' -> side == Side.WHITE
                    ? com.github.bhlangonijr.chesslib.Piece.WHITE_ROOK
                    : com.github.bhlangonijr.chesslib.Piece.BLACK_ROOK;
            case 'b' -> side == Side.WHITE
                    ? com.github.bhlangonijr.chesslib.Piece.WHITE_BISHOP
                    : com.github.bhlangonijr.chesslib.Piece.BLACK_BISHOP;
            case 'n' -> side == Side.WHITE
                    ? com.github.bhlangonijr.chesslib.Piece.WHITE_KNIGHT
                    : com.github.bhlangonijr.chesslib.Piece.BLACK_KNIGHT;
            default -> throw new OnlineMatchException(HttpStatus.BAD_REQUEST, "Invalid promotion piece.");
        };
    }

    private OnlineMatch requireParticipant(UUID playerId, UUID matchId) {
        OnlineMatch match = matches.lockById(matchId)
                .orElseThrow(() -> new OnlineMatchException(HttpStatus.NOT_FOUND, "Online match was not found."));
        if (!match.contains(playerId)) {
            throw new OnlineMatchException(HttpStatus.FORBIDDEN, "You are not a player in this match.");
        }
        return match;
    }

    private OnlineMatch requireActive(UUID playerId, UUID matchId) {
        OnlineMatch match = requireParticipant(playerId, matchId);
        if (match.status != OnlineMatchStatus.ACTIVE) {
            throw new OnlineMatchException(HttpStatus.CONFLICT, "The match is not active.");
        }
        return match;
    }

    private OnlineMatch current(UUID playerId) {
        return matches.findCurrentForPlayer(playerId).orElse(null);
    }

    private OnlineMatch createWaiting(AuthenticatedPlayer player, boolean randomQueue) {
        return matches.save(new OnlineMatch(
                UUID.randomUUID(),
                newRoomCode(),
                player.id(),
                player.displayName(),
                player.photoUrl(),
                randomQueue));
    }

    @Transactional
    public List<UUID> cancelExpiredWaitingMatches() {
        List<OnlineMatch> expired = matches.lockExpiredRandomQueue(
                Instant.now().minus(Duration.ofSeconds(30)));
        for (OnlineMatch match : expired) {
            match.status = OnlineMatchStatus.CANCELLED;
            match.updatedAt = Instant.now();
            refundWaitingReservation(match);
            matches.save(match);
        }
        return expired.stream().map(match -> match.id).toList();
    }

    @Transactional
    void cancelChallengeRoom(UUID ownerId, UUID matchId) {
        OnlineMatch match = matches.lockById(matchId).orElse(null);
        if (match == null || !match.whitePlayerId.equals(ownerId)
                || match.status != OnlineMatchStatus.WAITING) return;
        match.status = OnlineMatchStatus.CANCELLED;
        match.updatedAt = Instant.now();
        refundWaitingReservation(match);
        matches.save(match);
    }

    private OnlineMatch createWaiting(
            AuthenticatedPlayer player,
            boolean randomQueue,
            OnlineDtos.QueueRequest preferences,
            LeaderboardDtos.PlayerRatingDto profile) {
        OnlineMatch match = new OnlineMatch(
                UUID.randomUUID(),
                newRoomCode(),
                player.id(),
                player.displayName(),
                player.photoUrl(),
                randomQueue,
                preferences.timeControlMinutes(),
                preferences.region(),
                profile.country(),
                profile.rating(),
                preferences.ratingRange(),
                preferences.connectionQuality());
        match.entryCoins = randomQueue ? preferences.entryCoins() : 0;
        if (match.entryCoins > 0) {
            if (economy == null) throw new OnlineMatchException(HttpStatus.SERVICE_UNAVAILABLE,
                    "Play coin service is unavailable.");
            economy.spend(player.id(), "COINS", match.entryCoins,
                    "MATCH_ENTRY_RESERVED", "match:" + match.id + ":entry:" + player.id(),
                    "Online match entry reserved");
        }
        return matches.save(match);
    }

    private void activate(OnlineMatch match, AuthenticatedPlayer player) {
        if (match.entryCoins > 0) {
            if (economy == null) {
                throw new OnlineMatchException(HttpStatus.SERVICE_UNAVAILABLE,
                        "Coin entry service is unavailable.");
            }
            economy.spend(player.id(), "COINS", match.entryCoins,
                    "MATCH_ENTRY_RESERVED", "match:" + match.id + ":entry:" + player.id(),
                    "Online match entry reserved");
        }
        match.blackPlayerId = player.id();
        match.blackPlayerName = player.displayName();
        match.blackPlayerPhotoUrl = player.photoUrl();
        match.status = OnlineMatchStatus.ACTIVE;
        match.updatedAt = Instant.now();
        match.startedAt = match.updatedAt;
        match.turnStartedAt = match.updatedAt;
    }

    private String newRoomCode() {
        String code;
        do {
            StringBuilder builder = new StringBuilder("CV");
            for (int i = 0; i < 4; i++) {
                builder.append(CODE_ALPHABET[random.nextInt(CODE_ALPHABET.length)]);
            }
            code = builder.toString();
        } while (matches.findByRoomCodeIgnoreCase(code).isPresent());
        return code;
    }

    private void reconcileClock(OnlineMatch match, Instant now) {
        if (match.status != OnlineMatchStatus.ACTIVE || match.turnStartedAt == null) return;
        long elapsed = Math.max(0, Duration.between(match.turnStartedAt, now).toMillis());
        if ("white".equals(match.activeColor)) {
            match.whiteTimeMs = Math.max(0, match.whiteTimeMs - elapsed);
            if (match.whiteTimeMs == 0) finish(match, "0-1", "TIMEOUT");
        } else {
            match.blackTimeMs = Math.max(0, match.blackTimeMs - elapsed);
            if (match.blackTimeMs == 0) finish(match, "1-0", "TIMEOUT");
        }
        if (match.status == OnlineMatchStatus.ACTIVE) {
            match.turnStartedAt = now;
            match.updatedAt = now;
        }
    }

    private void finish(OnlineMatch match, String result, String reason) {
        match.status = OnlineMatchStatus.FINISHED;
        match.result = result;
        match.resultReason = reason;
        match.drawOfferedBy = null;
        match.turnStartedAt = null;
        match.whiteDisconnectedAt = null;
        match.blackDisconnectedAt = null;
        match.finishedAt = Instant.now();
        match.updatedAt = match.finishedAt;
        if (match.tournamentName == null || !match.moves.isEmpty()) ratings.settle(match);
        rewardPlayers(match);
        if (tournaments != null) tournaments.recordResult(match);
    }

    private void refundWaitingReservation(OnlineMatch match) {
        if (economy == null || match.entryCoins <= 0 || match.blackPlayerId != null) return;
        economy.grantCoins(match.whitePlayerId, match.entryCoins,
                "MATCH_ENTRY_RELEASED", "match:" + match.id + ":waiting-refund",
                "Cancelled matchmaking entry returned");
        match.coinPoolSettled = true;
    }

    private void rewardPlayers(OnlineMatch match) {
        if (economy == null || match.blackPlayerId == null) return;
        // Tournament entry pools and placement bonuses are awarded once by
        // TournamentService. Avoid paying normal match bonuses (especially to
        // absent players) on every knockout round.
        if (match.tournamentName != null) return;
        String prefix = "match:" + match.id + ":";
        if (match.entryCoins > 0 && !match.coinPoolSettled) {
            // Very short/abandoned matches cannot transfer the pool. Refund
            // both entries to reduce collusion and accidental disconnect loss.
            if ("1/2-1/2".equals(match.result)) {
                economy.grantCoins(match.whitePlayerId, match.entryCoins,
                        "RANKED_MATCH_REFUND", prefix + "refund:" + match.whitePlayerId,
                        "Ranked match entry returned");
                economy.grantCoins(match.blackPlayerId, match.entryCoins,
                        "RANKED_MATCH_REFUND", prefix + "refund:" + match.blackPlayerId,
                        "Ranked match entry returned");
            } else {
                UUID winner = "1-0".equals(match.result) ? match.whitePlayerId
                        : "0-1".equals(match.result) ? match.blackPlayerId : null;
                if (winner != null) {
                    economy.grantCoins(winner, match.entryCoins * 2,
                            "RANKED_MATCH_POOL", prefix + "pool", "Ranked match coin pool");
                }
            }
            match.coinPoolSettled = true;
            return;
        }
        economy.grantCoins(match.whitePlayerId, 20, "MATCH_COMPLETED",
                prefix + "complete:" + match.whitePlayerId, "Match completion reward");
        economy.grantCoins(match.blackPlayerId, 20, "MATCH_COMPLETED",
                prefix + "complete:" + match.blackPlayerId, "Match completion reward");
        UUID winner = "1-0".equals(match.result) ? match.whitePlayerId
                : "0-1".equals(match.result) ? match.blackPlayerId : null;
        if (winner != null) {
            economy.grantCoins(winner, 30, "MATCH_WON",
                    prefix + "win", "Match victory bonus");
        }
    }
}
