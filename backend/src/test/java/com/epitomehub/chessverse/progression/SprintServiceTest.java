package com.epitomehub.chessverse.progression;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;
import com.epitomehub.chessverse.economy.EconomyService;
import java.time.*;
import java.util.*;
import org.junit.jupiter.api.Test;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.datasource.embedded.*;
import org.springframework.web.server.ResponseStatusException;

class SprintServiceTest {
    private static final LocalDate DAY = LocalDate.of(2026,12,29);

    private SprintService.Attempt game(LocalDate day) {
        return new SprintService.Attempt(day,"game",List.of("f2f3","e7e5","g2g4","d8h4"),null,null,null);
    }

    @Test void replayAndValidate() {
        assertEquals(8,SprintService.verify(DAY,game(DAY)));
        for (String move : List.of("e2e4","e2e7","a0a1","f2f2")) {
            assertEquals(0,SprintService.verify(DAY,new SprintService.Attempt(
                    DAY,"game",List.of(move),null,null,null)));
        }
        assertEquals(1,SprintService.verify(DAY,new SprintService.Attempt(DAY,"easy-113",List.of("e8g6", "h7g8", "g6g7"),null,null,null)));
        assertEquals(2,SprintService.verify(DAY,new SprintService.Attempt(DAY,"easy-154",List.of("h6h7"),null,null,null)));
        assertEquals(4,SprintService.verify(DAY,new SprintService.Attempt(DAY,"easy-195",List.of("h4g6"),null,null,null)));
        assertEquals(16,SprintService.verify(DAY,new SprintService.Attempt(DAY,"easy-036",List.of("a1a8", "c1c8", "a8c8"),null,null,null)));
        assertEquals(4,new HashSet<>(SprintService.puzzles(DAY)).size());
        assertNotEquals(SprintService.puzzles(DAY),SprintService.puzzles(DAY.plusDays(1)));
    }

    @Test void awardOnceAndResetAfterMissedDay() {
        var db = new EmbeddedDatabaseBuilder().generateUniqueName(true).setType(EmbeddedDatabaseType.H2).build();
        try {
            var jdbc = new JdbcTemplate(db);
            jdbc.execute("create table player_account(id uuid primary key)");
            var script = new org.springframework.jdbc.datasource.init.ResourceDatabasePopulator(
                new org.springframework.core.io.ClassPathResource("db/migration/V101__daily_sprint.sql"));
            script.execute(db);
            UUID id = UUID.randomUUID();
            jdbc.update("insert into player_account values(?)",id);
            var wallet = mock(EconomyService.class);
            when(wallet.grantCoins(any(UUID.class),anyLong(),anyString(),anyString(),anyString())).thenReturn(true);
            var svc = new SprintService(jdbc,wallet,Clock.fixed(DAY.atStartOfDay().toInstant(ZoneOffset.UTC),ZoneOffset.UTC));
            assertEquals(0,svc.today(id).streak());
            UUID guest = UUID.randomUUID();
            jdbc.update("insert into player_account values(?)",guest);
            assertEquals(0,svc.submit(guest,new SprintService.Attempt(DAY,"easy-154",List.of("h6h7"),null,null,null)).awarded());
            assertEquals(0,svc.submit(guest,new SprintService.Attempt(DAY,"easy-113",List.of("e8g6","h7g8","g6g7"),null,null,null)).awarded());
            var third = new SprintService.Attempt(DAY,"easy-195",List.of("h4g6"),null,null,null);
            assertEquals(10,svc.submit(guest,third).awarded());
            assertEquals(0,svc.submit(guest,third).awarded());
            assertEquals(20,svc.submit(guest,game(DAY)).awarded());
            var bonus = new SprintService.Attempt(DAY,"easy-036",List.of("a1a8","c1c8","a8c8"),null,null,null);
            assertEquals(45,svc.submit(guest,bonus).awarded());
            assertEquals(31,svc.today(guest).progress());
            assertEquals(0,svc.today(id).progress());
            assertEquals(1,svc.today(guest).streak());
            assertEquals(0,svc.submit(guest,bonus).awarded());
            jdbc.execute("create table game_analysis_job(id uuid primary key,player_id uuid)");
            jdbc.execute("create table game_analysis_ply(job_id uuid,fen_before varchar,played_move varchar,best_move varchar,classification varchar)");
            UUID job = UUID.randomUUID();
            jdbc.update("insert into game_analysis_job values(?,?)",job,id);
            jdbc.update("insert into game_analysis_ply values(?,?,?,?,?)",job,"position","a2a3","e2e4","Mistake");
            var retry = new SprintService.Attempt(DAY,"retry",null,"position","a2a3","e2e4");
            assertThrows(ResponseStatusException.class,()->svc.submit(guest,retry));
            assertEquals(10,svc.submit(id,retry).awarded());
            assertEquals(0,svc.submit(id,retry).awarded());
            assertThrows(ResponseStatusException.class,()->svc.submit(id,game(DAY.minusDays(1))));
            jdbc.update("insert into daily_sprint values(?,?,?,?,?)",id,DAY.minusDays(1),31,6,null);
            jdbc.update("update daily_sprint set progress=23 where player_id=? and play_day=?",id,DAY);
            assertEquals(6,svc.today(id).streak());
            var result = svc.submit(id,game(DAY));
            assertEquals(45,result.awarded());
            assertEquals(7,result.streak());
            assertNotNull(result.piecesUntil());
            assertEquals(0,svc.submit(id,game(DAY)).awarded());
            verify(wallet,times(1)).grantCoins(eq(id),eq(45L),eq("MISSION_REWARD"),anyString(),anyString());
            var later = new SprintService(jdbc,wallet,Clock.fixed(DAY.plusDays(2).atStartOfDay().toInstant(ZoneOffset.UTC),ZoneOffset.UTC));
            assertEquals(0,later.today(id).streak());
            assertEquals(7,later.today(id).best());
        } finally { db.shutdown(); }
    }
}
