package com.epitomehub.chessverse.progression;

import com.epitomehub.chessverse.economy.EconomyService;
import com.github.bhlangonijr.chesslib.Board;
import com.github.bhlangonijr.chesslib.move.Move;
import java.io.*;
import java.nio.charset.StandardCharsets;
import java.sql.Date;
import java.sql.Timestamp;
import java.time.*;
import java.util.*;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;

@Service
class SprintService {
    private static final int PUZZLES = 7, GAME = 8, RETRY = 16, ALL = 31;
    private static final Map<String,String> POSITIONS = positions();
    private final JdbcTemplate db;
    private final EconomyService economy;
    private final Clock clock;

    @Autowired
    SprintService(JdbcTemplate db, EconomyService economy) {
        this(db, economy, Clock.systemUTC());
    }

    SprintService(JdbcTemplate db, EconomyService economy, Clock clock) {
        this.db = db;
        this.economy = economy;
        this.clock = clock;
    }

    record Attempt(LocalDate day, String task, List<String> moves, String fen, String played, String better) {}
    record Status(LocalDate day, List<String> puzzles, int progress, int streak, int best,
                  Instant piecesUntil, int awarded) {}
    private record Entry(int progress, int streak) {}

    private static Map<String,String> positions() {
        var map = new LinkedHashMap<String,String>();
        try (var in = new BufferedReader(new InputStreamReader(
                SprintService.class.getResourceAsStream("/sprint-puzzles.tsv"), StandardCharsets.UTF_8))) {
            for (String line : in.lines().toList()) {
                if (line.startsWith("#")) continue;
                String[] pair = line.split("\t");
                map.put(pair[0], pair[1]);
            }
        } catch (IOException e) {
            throw new UncheckedIOException(e);
        }
        return Collections.unmodifiableMap(map);
    }

    static List<String> puzzles(LocalDate day) {
        var pool = List.copyOf(POSITIONS.keySet());
        return java.util.stream.IntStream.range(0,4)
                .mapToObj(i -> pool.get(Math.floorMod(day.toEpochDay()*7 + i*41, pool.size()))).toList();
    }

    private Entry entry(UUID player, LocalDate day) {
        return db.query("""
                select play_day, progress, streak from daily_sprint
                where player_id=? and play_day between ? and ? order by play_day desc
                """, rs -> {
                    int progress = 0;
                    while (rs.next()) {
                        if (rs.getDate(1).toLocalDate().equals(day)) progress = rs.getInt(2);
                        if (rs.getInt(3) > 0) return new Entry(progress,rs.getInt(3));
                    }
                    return new Entry(progress,0);
                }, player, Date.valueOf(day.minusDays(1)), Date.valueOf(day));
    }

    private Status status(UUID player, LocalDate day, Entry state, int awarded) {
        return db.query("""
                select coalesce(max(streak),0),max(case when mod(streak,7)=0 then completed_at end)
                from daily_sprint where player_id=? and streak>0
                """, rs -> {
                    rs.next();
                    Timestamp trial = rs.getTimestamp(2);
                    return new Status(day,puzzles(day),state.progress,state.streak,rs.getInt(1),
                            trial == null ? null : trial.toInstant().plus(Duration.ofDays(1)),awarded);
                }, player);
    }

    @Transactional(readOnly=true)
    Status today(UUID player) {
        LocalDate day = LocalDate.now(clock);
        return status(player,day,entry(player,day),0);
    }

    @Transactional
    Status submit(UUID player, Attempt attempt) {
        LocalDate day = LocalDate.now(clock);
        if (attempt == null || !day.equals(attempt.day)) throw new ResponseStatusException(HttpStatus.CONFLICT);
        int bit = "retry".equals(attempt.task) ? verifiedRetry(player,attempt) : verify(day,attempt);
        if (bit == 0) throw new ResponseStatusException(HttpStatus.BAD_REQUEST,"Invalid sprint result");
        db.queryForObject("select id from player_account where id=? for update",UUID.class,player);
        Entry before = entry(player,day);
        if ((before.progress & bit) != 0) return status(player,day,before,0);
        int next = before.progress | bit;
        boolean done = next == ALL;
        int streak = before.streak + (done ? 1 : 0);
        Timestamp completed = done ? Timestamp.from(clock.instant()) : null;
        int updated = db.update("""
                update daily_sprint set progress=?,streak=?,completed_at=? where player_id=? and play_day=?
                """,next,done ? streak : 0,completed,player,Date.valueOf(day));
        if (updated == 0) db.update("""
                insert into daily_sprint(player_id,play_day,progress,streak,completed_at) values(?,?,?,?,?)
                """,player,Date.valueOf(day),next,done ? streak : 0,completed);
        int coins = bit == GAME ? 20 : bit == RETRY || (next & PUZZLES) == PUZZLES ? 10 : 0;
        if (done) coins += 25 + switch ((streak-1)%7) {case 0 -> 10; case 2 -> 30; default -> 0;};
        if (coins > 0 && !economy.grantCoins(player,coins,"MISSION_REWARD",
                "sprint:"+day+":"+bit,"Daily sprint")) throw new IllegalStateException("Sprint credit conflict");
        return status(player,day,new Entry(next,streak),coins);
    }

    private int verifiedRetry(UUID player, Attempt attempt) {
        if (attempt.fen == null || attempt.fen.length()>128 || attempt.played == null ||
                attempt.better == null || attempt.played.equals(attempt.better) ||
                attempt.played.length()>5 || attempt.better.length()>5) return 0;
        Boolean found = db.queryForObject("""
                select exists(select 1 from game_analysis_job j join game_analysis_ply p on j.id=p.job_id
                where j.player_id=? and p.fen_before=? and p.played_move=? and p.best_move=?
                and lower(p.classification) in ('mistake','inaccuracy','blunder'))
                """,Boolean.class,player,attempt.fen,attempt.played,attempt.better);
        return Boolean.TRUE.equals(found) ? RETRY : 0;
    }

    // Replay the submitted line from a trusted position. No client supplied reward or FEN.
    static int verify(LocalDate day, Attempt a) {
        if (a.task == null || a.moves == null || a.moves.size()>512) return 0;
        int slot = puzzles(day).indexOf(a.task);
        if (slot < 0 && !a.task.equals("game")) return 0;
        if (slot >= 0 && a.moves.size()>16) return 0;
        Board board = new Board();
        if (slot >= 0) board.loadFromFen(POSITIONS.get(a.task));
        for (String text : a.moves) {
            Move move = legal(board,text);
            if (move == null || !board.doMove(move)) return 0;
        }
        if (slot >= 0) return board.isMated() && a.moves.size()%2==1 ? (slot==3 ? RETRY : 1<<slot) : 0;
        return board.isMated() || board.isDraw() ? GAME : 0;
    }

    private static Move legal(Board board,String text) {
        if (text == null || !text.matches("[a-h][1-8][a-h][1-8][qrbn]?")) return null;
        for (Move move : board.legalMoves()) if (move.toString().equals(text)) return move;
        return null;
    }
}
