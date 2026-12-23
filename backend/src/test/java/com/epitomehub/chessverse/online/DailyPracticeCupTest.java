package com.epitomehub.chessverse.online;

import com.epitomehub.chessverse.auth.AuthenticatedPlayer;
import com.epitomehub.chessverse.auth.PlayerAuthenticationService;
import org.springframework.test.web.servlet.setup.MockMvcBuilders;
import static org.mockito.Mockito.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.core.io.ClassPathResource;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.datasource.DriverManagerDataSource;
import org.springframework.jdbc.datasource.init.ResourceDatabasePopulator;
import static org.junit.jupiter.api.Assertions.*;

class DailyPracticeCupTest {
    @Test void soloStartRealJoinResumeAndLegalTurns() throws Exception {
        var ds=new DriverManagerDataSource("jdbc:h2:mem:"+UUID.randomUUID()+
                ";MODE=PostgreSQL;NON_KEYWORDS=DAY;DB_CLOSE_DELAY=-1","sa","");
        var db=new JdbcTemplate(ds);
        db.execute("create table player_account(id uuid primary key)");
        new ResourceDatabasePopulator(new ClassPathResource(
                "db/migration/V97__daily_practice_cup.sql"),new ClassPathResource(
                "db/migration/V98__practice_cup_lobby_and_finish.sql"),new ClassPathResource(
                "db/migration/V99__practice_cup_reply_delay.sql"),new ClassPathResource(
                "db/migration/V100__daily_practice_knockout.sql")).execute(ds);
        var alice=new AuthenticatedPlayer(UUID.randomUUID(),"alice","Alice",null);
        var bob=new AuthenticatedPlayer(UUID.randomUUID(),"bob","Bob",null);
        db.update("insert into player_account values(?),(?)",alice.id(),bob.id());
        var service=new DailyPracticeCup(db);
        var auth=mock(PlayerAuthenticationService.class);
        when(auth.requireBearer("Bearer test")).thenReturn(alice);
        var mvc=MockMvcBuilders.standaloneSetup(new DailyPracticeCupController(auth,service)).build();
        String api="/api/v1/community/practice-cups";
        mvc.perform(post(api+"/today").header("Authorization","Bearer test"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.mySeat").value(0))
                .andExpect(jsonPath("$.seats.length()").value(1))
                .andExpect(jsonPath("$.seats[0].bot").value(false))
                .andExpect(jsonPath("$.games.length()").value(0));
        var cup=service.join(alice);
        assertEquals(1,cup.seats().size());
        assertTrue(cup.lobbySeconds()>0 && cup.lobbySeconds()<=60);
        assertTrue(cup.games().isEmpty());
        UUID cupId=cup.id();
        assertThrows(OnlineMatchException.class,()->service.enter(cupId,1,alice.id(),null,null));
        // Age the same live cup instead of sleeping a minute in the test.
        for (int elapsed : new int[]{9,10,19,20,30,40,50,59}) {
            db.update("update practice_cup set starts_at=? where id=?",
                    java.sql.Timestamp.from(java.time.Instant.now().plusSeconds(60-elapsed)), cupId);
            var roster=service.standings(cupId,alice.id());
            assertEquals(0,roster.seats().stream().filter(DailyPracticeCup.Seat::isBot).count());
            assertTrue(roster.games().isEmpty());
        }
        db.update("update practice_cup set starts_at=? where id=?",
                java.sql.Timestamp.from(java.time.Instant.now().plusSeconds(39)), cupId);
        var visibleBots=service.standings(cupId,alice.id()).seats().stream()
                .filter(DailyPracticeCup.Seat::isBot).toList();
        var lobby=service.join(bob);
        assertEquals(cup.id(),lobby.id());
        assertEquals(2,lobby.seats().size());
        assertTrue(lobby.seats().containsAll(visibleBots));
        assertTrue(lobby.seats().stream().anyMatch(seat -> bob.id().equals(seat.player())));
        db.update("update practice_cup set starts_at=? where id=?",java.sql.Timestamp.from(java.time.Instant.now().minusSeconds(1)),cupId);
        cup=service.standings(cupId,alice.id());
        assertEquals(4,cup.seats().stream().filter(DailyPracticeCup.Seat::isBot).count());
        var late=new AuthenticatedPlayer(UUID.randomUUID(),"late","Late",null);
        db.update("insert into player_account values(?)",late.id());
        UUID soloId=service.join(late).id();
        assertNotEquals(cupId,soloId);
        db.update("update practice_cup set starts_at=? where id=?",
                java.sql.Timestamp.from(java.time.Instant.now().minusSeconds(1)),soloId);
        // Only a solo entrant faces a bot on board one.
        var next=service.enter(soloId,1,late.id(),"e2e4",0);
        assertEquals(1,next.ply());
        var due=db.queryForObject("select bot_reply_at from practice_cup_game where cup_id=? and board_no=1",
                java.sql.Timestamp.class,soloId);
        assertTrue(due.toInstant().isAfter(java.time.Instant.now()));
        assertEquals(next.fen(),service.enter(soloId,1,late.id(),null,null).fen());
        assertEquals(due,db.queryForObject("select bot_reply_at from practice_cup_game where cup_id=? and board_no=1",
                java.sql.Timestamp.class,soloId));
        db.update("update practice_cup_game set bot_reply_at=? where cup_id=? and board_no=1",
                java.sql.Timestamp.from(java.time.Instant.now().minusSeconds(1)),soloId);
        next=service.enter(soloId,1,late.id(),null,null);
        assertEquals(2,next.ply());
        assertThrows(OnlineMatchException.class,()->service.enter(soloId,1,late.id(),"e2e4",0));
        assertEquals(next.fen(),service.enter(soloId,1,late.id(),null,null).fen());
        assertEquals(4,cup.games().size()); // two opening games and two bye entries
        var game=service.enter(cup.id(),1,alice.id(),null,null);
        assertEquals(0,game.ply());
        mvc.perform(post(api+"/"+cupId+"/boards/1").header("Authorization","Bearer test")
                .contentType("application/json").content("{}"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.cup.seats[5].bot").value(true))
                .andExpect(jsonPath("$.legal").isArray()).andExpect(jsonPath("$.ply").value(0));

        var waiting=service.enter(cupId,1,alice.id(),"e2e4",0);
        assertEquals(1,waiting.ply());
        assertNull(db.queryForObject("select bot_reply_at from practice_cup_game where cup_id=? and board_no=1",
                java.sql.Timestamp.class,cupId));
        assertThrows(OnlineMatchException.class,()->service.enter(cupId,1,alice.id(),"e7e5",1));
        assertThrows(OnlineMatchException.class,()->service.enter(cupId,2,bob.id(),null,null));
        assertEquals(cupId,service.join(bob).id());
        var controller=new DailyPracticeCupController(auth,service);
        when(auth.requireBearer("Bearer second")).thenReturn(bob);
        var visible=controller.standings("Bearer second",cupId);
        assertEquals("e2e4",visible.games().getFirst().moves());
        assertEquals("",visible.games().get(1).moves());
        assertEquals(2,service.enter(cupId,1,bob.id(),"e7e5",1).ply());

        var opening=cup.games().get(1);
        assertTrue(opening.started());
        assertTrue(opening.moves().split(" ").length<=24);
        var continued=service.standings(cupId,alice.id()).games().get(1);
        assertTrue(continued.moves().startsWith(opening.moves()));
        var board=new com.github.bhlangonijr.chesslib.Board();
        for(var move:continued.moves().split(" ")) DailyPracticeCup.apply(board,move);
        assertEquals(DailyPracticeCup.result(board),continued.result());

        // Resolve the opening round with a draw and check the reversed replay.
        db.update("update practice_cup_game set result=case when board_no=1 then '1/2-1/2' else '1-0' end where cup_id=? and result<>'BYE'",cupId);
        var replay=service.standings(cupId,alice.id()).games().getLast();
        assertEquals(1,replay.round());
        assertEquals(1,replay.white());
        assertEquals(0,replay.black());
        assertEquals("*",replay.result());
        db.update("update practice_cup_game set result='0-1' where cup_id=? and board_no=?",cupId,replay.number());
        var semis=service.standings(cupId,alice.id()).games().stream().filter(g->g.round()==2).toList();
        assertEquals(2,semis.size());
        assertEquals(0,semis.getFirst().white());
        assertTrue(service.recentWinners().isEmpty());
        db.update("update practice_cup_game set result='1-0' where cup_id=? and round_no=2",cupId);
        var last=service.standings(cupId,alice.id()).games().getLast();
        assertEquals(3,last.round());
        assertEquals(0,last.white());
        db.update("update practice_cup_game set result='1-0' where cup_id=? and round_no=3",cupId);
        service.finishReadyCups();
        var winners=service.recentWinners();
        assertEquals(1,winners.size());
        assertEquals("Alice",winners.getFirst().name());
        UUID nextCup=service.join(alice).id();
        assertNotEquals(cupId,nextCup);
        assertEquals(nextCup,service.join(alice).id());
        assertEquals(nextCup,service.join(bob).id());
        assertEquals(winners,service.recentWinners());
    }
}
