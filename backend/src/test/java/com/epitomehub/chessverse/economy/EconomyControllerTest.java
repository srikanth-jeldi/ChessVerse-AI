package com.epitomehub.chessverse.economy;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;
import tools.jackson.databind.ObjectMapper;

@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("test")
class EconomyControllerTest {
    @Test
    void socialBonusRequiresVerifiedIdentityAndIsOnceAcrossProviders() throws Exception {
        String token = guest(UUID.randomUUID().toString());
        UUID playerId = UUID.fromString(json.readTree(mockMvc.perform(get("/api/auth/me")
                .header("Authorization", "Bearer " + token)).andReturn().getResponse().getContentAsString()).path("id").asText());
        mockMvc.perform(get("/api/v1/economy/wallet").header("Authorization", "Bearer " + token))
                .andExpect(jsonPath("$.coins").value(100));
        for (String provider : new String[]{"google", "facebook"}) {
            jdbc.update("insert into oauth_identity(id,provider,subject,player_id,created_at) values(?,?,?,?,current_timestamp)",
                    UUID.randomUUID(), provider, UUID.randomUUID().toString(), playerId);
            for (int repeat = 0; repeat < 2; repeat++) {
                mockMvc.perform(get("/api/v1/economy/wallet").header("Authorization", "Bearer " + token))
                        .andExpect(status().isOk()).andExpect(jsonPath("$.coins").value(150));
            }
        }
        org.junit.jupiter.api.Assertions.assertEquals(1, jdbc.queryForObject(
                "select count(*) from economy_transaction where player_id=? and reference_key='social-login-bonus:v1'",
                Integer.class, playerId));
    }
    @Autowired MockMvc mockMvc;
    @Autowired ObjectMapper json;
    @Autowired JdbcTemplate jdbc;
    @Autowired EconomyService economy;
    @Autowired PurchaseService purchases;

    @BeforeEach
    void schema() {
        jdbc.execute("create table if not exists player_wallet(player_id uuid primary key,coin_balance bigint not null,diamond_balance bigint not null,created_at timestamp with time zone not null,updated_at timestamp with time zone not null)");
        jdbc.execute("alter table player_wallet add column if not exists coin_debt bigint default 0 not null");
        jdbc.execute("create table if not exists economy_transaction(id uuid primary key,player_id uuid not null,currency varchar(16) not null,amount bigint not null,balance_after bigint not null,transaction_type varchar(40) not null,reference_key varchar(160) not null,description varchar(160) not null,created_at timestamp with time zone not null,unique(player_id,reference_key))");
        jdbc.execute("create table if not exists cosmetic_item(id uuid primary key,slug varchar(80),category varchar(24),name varchar(80),description varchar(200),price_currency varchar(16),price_amount bigint,primary_color varchar(9),secondary_color varchar(9),asset_key varchar(120),sort_order int,active boolean)");
        jdbc.execute("create table if not exists player_cosmetic_inventory(player_id uuid,item_id uuid,acquired_at timestamp with time zone,primary key(player_id,item_id))");
        jdbc.execute("create table if not exists player_cosmetic_loadout(player_id uuid primary key,board_item_id uuid,pieces_item_id uuid,effect_item_id uuid,frame_item_id uuid,updated_at timestamp with time zone)");
        jdbc.execute("create table if not exists purchase_product(id uuid primary key,sku varchar(80) unique,display_name varchar(100),description varchar(220),grant_currency varchar(16),grant_amount bigint,price_minor bigint,price_currency char(3),active boolean,sort_order int,created_at timestamp with time zone,updated_at timestamp with time zone)");
        jdbc.execute("create table if not exists purchase_order(id uuid primary key,player_id uuid,product_id uuid,provider varchar(24),status varchar(24),idempotency_key uuid,price_minor bigint,price_currency char(3),grant_currency varchar(16),grant_amount bigint,provider_order_id varchar(180),provider_transaction_hash char(64),failure_code varchar(80),created_at timestamp with time zone,updated_at timestamp with time zone,verified_at timestamp with time zone,fulfilled_at timestamp with time zone,unique(player_id,idempotency_key),unique(provider,provider_transaction_hash))");
        jdbc.execute("create table if not exists purchase_reversal(order_id uuid primary key,player_id uuid,coins_revoked bigint,coin_debt_added bigint,provider_event_hash char(64),created_at timestamp with time zone)");
        jdbc.execute("create table if not exists purchase_provider_event(id uuid primary key,provider varchar(24),event_id_hash char(64),event_type varchar(80),payload_hash char(64),processing_status varchar(24),received_at timestamp with time zone,processed_at timestamp with time zone,unique(provider,event_id_hash))");
        jdbc.execute("merge into cosmetic_item key(id) values('41000000-0000-0000-0000-000000000001','royal-walnut','BOARD','Royal Walnut','Classic','FREE',0,'#E7D6B0','#6E4128',null,10,true)");
        jdbc.execute("merge into cosmetic_item key(id) values('42000000-0000-0000-0000-000000000001','classic-staunton','PIECES','Classic Staunton','Classic','FREE',0,'#FFFFFF','#111111','staunton',10,true)");
        jdbc.execute("merge into cosmetic_item key(id) values('41000000-0000-0000-0000-000000000099','test-board','BOARD','Test Board','Test purchase','COINS',300,'#EEEEEE','#333333',null,99,true)");
        jdbc.execute("merge into cosmetic_item key(id) values('44000000-0000-0000-0000-000000000099','test-badge','FRAME','Test Badge','Test profile badge','COINS',200,'#F4C75B','#071625','master',99,true)");
        jdbc.execute("merge into purchase_product key(id) values('43000000-0000-0000-0000-000000000001','test_coins','Test Coins','Test pack','COINS',500,38000,'INR',true,1,current_timestamp,current_timestamp)");
    }

    @Test
    void createsWelcomeWalletOnceAndReturnsImmutableHistory() throws Exception {
        String token = guest(UUID.randomUUID().toString());

        mockMvc.perform(get("/api/v1/economy/wallet").header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.coins").value(100))
                .andExpect(jsonPath("$.diamonds").value(10));
        mockMvc.perform(get("/api/v1/economy/wallet").header("Authorization", "Bearer " + token))
                .andExpect(status().isOk());
        mockMvc.perform(get("/api/v1/economy/history").header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.transactions.length()").value(2));
    }

    @Test
    void idempotentRewardCannotBeClaimedTwice() throws Exception {
        String token = guest(UUID.randomUUID().toString());
        UUID playerId = UUID.fromString(json.readTree(mockMvc.perform(get("/api/auth/me")
                .header("Authorization", "Bearer " + token)).andReturn().getResponse().getContentAsString()).path("id").asText());

        org.junit.jupiter.api.Assertions.assertTrue(economy.grantCoins(playerId, 100, "REWARDED_AD", "ad:tx-1", "Rewarded video"));
        org.junit.jupiter.api.Assertions.assertFalse(economy.grantCoins(playerId, 100, "REWARDED_AD", "ad:tx-1", "Rewarded video"));
        mockMvc.perform(get("/api/v1/economy/wallet").header("Authorization", "Bearer " + token))
                .andExpect(status().isOk()).andExpect(jsonPath("$.coins").value(200));
    }

    @Test
    void badgeRewardIsAllowlistedAndCanOnlyBeClaimedOnce() throws Exception {
        String authorization = "Bearer " + guest(UUID.randomUUID().toString());
        String request = "{\"code\":\"FIRST_MOVE\"}";

        mockMvc.perform(post("/api/v1/economy/badge-reward")
                        .header("Authorization", authorization)
                        .contentType(MediaType.APPLICATION_JSON).content(request))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.granted").value(true))
                .andExpect(jsonPath("$.coinsGranted").value(10))
                .andExpect(jsonPath("$.wallet.coins").value(110));
        mockMvc.perform(post("/api/v1/economy/badge-reward")
                        .header("Authorization", authorization)
                        .contentType(MediaType.APPLICATION_JSON).content(request))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.granted").value(false))
                .andExpect(jsonPath("$.coinsGranted").value(0))
                .andExpect(jsonPath("$.wallet.coins").value(110));
        mockMvc.perform(post("/api/v1/economy/badge-reward")
                        .header("Authorization", authorization)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"code\":\"NOT_A_REAL_BADGE\"}"))
                .andExpect(status().isBadRequest());
    }

    @Test
    void rewardedAdsGrant30CoinsWithDailyCapAndCooldown() throws Exception {
        String token = guest(UUID.randomUUID().toString());
        UUID playerId = UUID.fromString(json.readTree(mockMvc.perform(get("/api/auth/me")
                .header("Authorization", "Bearer " + token)).andReturn().getResponse()
                .getContentAsString()).path("id").asText());

        org.junit.jupiter.api.Assertions.assertTrue(economy.grantRewardedAd(playerId, "reward-1"));
        org.junit.jupiter.api.Assertions.assertFalse(economy.grantRewardedAd(playerId, "cooldown-blocked"));
        jdbc.update("""
                update economy_transaction set created_at=dateadd('SECOND', -16, current_timestamp)
                where player_id=? and transaction_type='REWARDED_AD'
                """, playerId);
        org.junit.jupiter.api.Assertions.assertTrue(economy.grantRewardedAd(playerId, "reward-2"));
        org.junit.jupiter.api.Assertions.assertFalse(economy.grantRewardedAd(playerId, "cooldown-blocked-2"));
        for (int index = 3; index <= 15; index++) {
            jdbc.update("""
                    update economy_transaction set created_at=dateadd('SECOND', -16, current_timestamp)
                    where player_id=? and transaction_type='REWARDED_AD'
                    """, playerId);
            org.junit.jupiter.api.Assertions.assertTrue(
                    economy.grantRewardedAd(playerId, "reward-" + index));
        }
        org.junit.jupiter.api.Assertions.assertFalse(economy.grantRewardedAd(playerId, "reward-16"));

        mockMvc.perform(get("/api/v1/economy/rewards")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.wallet.coins").value(550))
                .andExpect(jsonPath("$.coinsPerAd").value(30))
                .andExpect(jsonPath("$.rewardedAdsUsed").value(15))
                .andExpect(jsonPath("$.rewardedAdsRemaining").value(0))
                .andExpect(jsonPath("$.nextRewardedAdAt").isNotEmpty());
    }

    @Test
    void admobCallbackAcceptsTheDocumentedNumericAdUnitId() {
        AdMobRewardController controller = new AdMobRewardController(
                null, economy, "ca-app-pub-9061518700917881/3857200476");
        org.junit.jupiter.api.Assertions.assertTrue(controller.matchesExpectedAdUnit("3857200476"));
        org.junit.jupiter.api.Assertions.assertTrue(controller.matchesExpectedAdUnit(
                "ca-app-pub-9061518700917881/3857200476"));
        org.junit.jupiter.api.Assertions.assertFalse(controller.matchesExpectedAdUnit("7417916394"));
        org.junit.jupiter.api.Assertions.assertTrue(controller.isVerificationTestAdUnit("1234567890"));
        org.junit.jupiter.api.Assertions.assertFalse(controller.isVerificationTestAdUnit("3857200476"));
    }

    @Test
    void verifiedRewardSurvivesGuestSessionReplacementAndCallbackRetry() throws Exception {
        String installation = UUID.randomUUID().toString();
        String oldToken = guest(installation);
        UUID playerId = UUID.fromString(json.readTree(mockMvc.perform(get("/api/auth/me")
                .header("Authorization", "Bearer " + oldToken)).andReturn().getResponse()
                .getContentAsString()).path("id").asText());
        // Stub only Google's signature boundary; exercise the real callback,
        // wallet/ledger transaction, session replacement and authenticated API.
        AdMobRewardVerifier verifier = org.mockito.Mockito.mock(AdMobRewardVerifier.class);
        org.mockito.Mockito.when(verifier.verify("verified-query")).thenReturn(java.util.Map.of(
                "custom_data", "chessverse_coins_v1", "ad_unit", "3857200476",
                "transaction_id", "session-reward-" + playerId, "user_id", playerId.toString()));
        AdMobRewardController callback = new AdMobRewardController(verifier, economy,
                "ca-app-pub-9061518700917881/3857200476");
        var request = new org.springframework.mock.web.MockHttpServletRequest();
        request.setQueryString("verified-query");
        String newToken = guest(installation);
        callback.callback(request);
        callback.callback(request);
        mockMvc.perform(get("/api/v1/economy/rewards").header("Authorization", "Bearer " + oldToken))
                .andExpect(status().isUnauthorized());
        mockMvc.perform(get("/api/v1/economy/rewards").header("Authorization", "Bearer " + newToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.wallet.coins").value(130))
                .andExpect(jsonPath("$.rewardedAdsRemaining").value(14));
    }

    @Test
    void purchaseIsPermanentButOnlyExplicitEquipChangesTheLoadout() throws Exception {
        String installation = UUID.randomUUID().toString();
        String token = guest(installation);
        String authorization = "Bearer " + token;
        UUID playerId = UUID.fromString(json.readTree(mockMvc.perform(get("/api/auth/me")
                .header("Authorization", authorization)).andReturn().getResponse()
                .getContentAsString()).path("id").asText());
        economy.grantCoins(playerId, 600, "TEST_SETUP", "setup:board:" + playerId,
                "Test shop balance");
        String item = "41000000-0000-0000-0000-000000000099";
        mockMvc.perform(post("/api/v1/shop/items/" + item + "/purchase").header("Authorization", authorization))
                .andExpect(status().isOk()).andExpect(jsonPath("$.wallet.coins").value(400))
                .andExpect(jsonPath("$.items[1].owned").value(true))
                .andExpect(jsonPath("$.items[1].equipped").value(false));
        mockMvc.perform(post("/api/v1/shop/items/" + item + "/purchase").header("Authorization", authorization))
                .andExpect(status().isOk()).andExpect(jsonPath("$.wallet.coins").value(400))
                .andExpect(jsonPath("$.items[1].equipped").value(false));
        mockMvc.perform(put("/api/v1/shop/loadout/BOARD").header("Authorization", authorization)
                        .contentType(MediaType.APPLICATION_JSON).content("{\"itemId\":\"" + item + "\"}"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.items[1].equipped").value(true));
        // A restarted guest obtains a fresh session for the same installation.
        String restarted = "Bearer " + guest(installation);
        mockMvc.perform(get("/api/v1/shop").header("Authorization", restarted))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.wallet.coins").value(400))
                .andExpect(jsonPath("$.items[?(@.id == '" + item + "')].owned").value(true))
                .andExpect(jsonPath("$.items[?(@.id == '" + item + "')].equipped").value(true));
        mockMvc.perform(post("/api/v1/shop/items/" + item + "/purchase").header("Authorization", restarted))
                .andExpect(status().isOk()).andExpect(jsonPath("$.wallet.coins").value(400));
    }

    @Test
    void coinBadgeIsPermanentAndEquipsToAccountFrameSlot() throws Exception {
        String token = guest(UUID.randomUUID().toString());
        String authorization = "Bearer " + token;
        UUID playerId = UUID.fromString(json.readTree(mockMvc.perform(get("/api/auth/me")
                .header("Authorization", authorization)).andReturn().getResponse()
                .getContentAsString()).path("id").asText());
        economy.grantCoins(playerId, 600, "TEST_SETUP", "setup:badge:" + playerId,
                "Test shop balance");
        String item = "44000000-0000-0000-0000-000000000099";
        mockMvc.perform(post("/api/v1/shop/items/" + item + "/purchase").header("Authorization", authorization))
                .andExpect(status().isOk()).andExpect(jsonPath("$.wallet.coins").value(500));
        mockMvc.perform(put("/api/v1/shop/loadout/FRAME").header("Authorization", authorization)
                        .contentType(MediaType.APPLICATION_JSON).content("{\"itemId\":\"" + item + "\"}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.items[?(@.id == '" + item + "')].equipped").value(true));
    }

    @Test
    void boardAndPiecesCanReturnToTheBaseAppAppearance() throws Exception {
        String authorization = "Bearer " + guest(UUID.randomUUID().toString());

        mockMvc.perform(put("/api/v1/shop/loadout/BOARD").header("Authorization", authorization)
                        .contentType(MediaType.APPLICATION_JSON).content("{\"itemId\":null}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.items[?(@.category == 'BOARD' && @.equipped == true)]").isEmpty());
        mockMvc.perform(put("/api/v1/shop/loadout/PIECES").header("Authorization", authorization)
                        .contentType(MediaType.APPLICATION_JSON).content("{\"itemId\":null}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.items[?(@.category == 'PIECES' && @.equipped == true)]").isEmpty());
    }

    @Test
    void premiumPiecesRequireExplicitEquipForANewPlayer() throws Exception {
        String authorization = "Bearer " + guest(UUID.randomUUID().toString());
        String premiumPieces = "42000000-0000-0000-0000-000000000001";

        mockMvc.perform(get("/api/v1/shop").header("Authorization", authorization))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.items[?(@.category == 'PIECES' && @.equipped == true)]").isEmpty());
        mockMvc.perform(put("/api/v1/shop/loadout/PIECES").header("Authorization", authorization)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"itemId\":\"" + premiumPieces + "\"}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.items[?(@.id == '" + premiumPieces + "')].equipped").value(true));
        mockMvc.perform(put("/api/v1/shop/loadout/PIECES").header("Authorization", authorization)
                        .contentType(MediaType.APPLICATION_JSON).content("{\"itemId\":null}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.items[?(@.category == 'PIECES' && @.equipped == true)]").isEmpty());
    }

    @Test
    void realMoneyOrderUsesServerPriceAndIsIdempotent() throws Exception {
        String token = guest(UUID.randomUUID().toString());
        String authorization = "Bearer " + token;
        String product = "43000000-0000-0000-0000-000000000001";
        String key = UUID.randomUUID().toString();
        String request = "{\"productId\":\"" + product + "\",\"idempotencyKey\":\"" + key
                + "\",\"provider\":\"GOOGLE_PLAY\",\"priceMinor\":1}";
        String first = mockMvc.perform(post("/api/v1/purchases/orders").header("Authorization", authorization)
                        .contentType(MediaType.APPLICATION_JSON).content(request))
                .andExpect(status().isOk()).andExpect(jsonPath("$.priceMinor").value(38000))
                .andExpect(jsonPath("$.status").value("CREATED"))
                .andReturn().getResponse().getContentAsString();
        String second = mockMvc.perform(post("/api/v1/purchases/orders").header("Authorization", authorization)
                        .contentType(MediaType.APPLICATION_JSON).content(request))
                .andExpect(status().isOk()).andReturn().getResponse().getContentAsString();
        org.junit.jupiter.api.Assertions.assertEquals(json.readTree(first).path("id").asText(),
                json.readTree(second).path("id").asText());
    }

    @Test
    void disabledWebGatewayFailsClosedWithoutAttemptingPayment() throws Exception {
        String token = guest(UUID.randomUUID().toString());
        String request = "{\"productId\":\"43000000-0000-0000-0000-000000000001\","
                + "\"idempotencyKey\":\"" + UUID.randomUUID() + "\",\"provider\":\"RAZORPAY\"}";
        mockMvc.perform(post("/api/v1/purchases/orders").header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON).content(request))
                .andExpect(status().isServiceUnavailable());
    }

    @Test
    void verifiedReceiptCreditsCoinsOnceAndNeverStoresRawTransactionId() throws Exception {
        String token = guest(UUID.randomUUID().toString());
        UUID playerId = UUID.fromString(json.readTree(mockMvc.perform(get("/api/auth/me")
                .header("Authorization", "Bearer " + token)).andReturn().getResponse().getContentAsString()).path("id").asText());
        String request = "{\"productId\":\"43000000-0000-0000-0000-000000000001\","
                + "\"idempotencyKey\":\"" + UUID.randomUUID() + "\",\"provider\":\"GOOGLE_PLAY\"}";
        UUID orderId = UUID.fromString(json.readTree(mockMvc.perform(post("/api/v1/purchases/orders")
                        .header("Authorization", "Bearer " + token).contentType(MediaType.APPLICATION_JSON).content(request))
                .andReturn().getResponse().getContentAsString()).path("id").asText());

        purchases.fulfillVerified(playerId, orderId, "GOOGLE_PLAY", "test_coins", "raw-secret-token-123");
        purchases.fulfillVerified(playerId, orderId, "GOOGLE_PLAY", "test_coins", "raw-secret-token-123");

        mockMvc.perform(get("/api/v1/economy/wallet").header("Authorization", "Bearer " + token))
                .andExpect(status().isOk()).andExpect(jsonPath("$.coins").value(600));
        String stored = jdbc.queryForObject("select provider_transaction_hash from purchase_order where id=?",
                String.class, orderId);
        org.junit.jupiter.api.Assertions.assertNotEquals("raw-secret-token-123", stored);
        org.junit.jupiter.api.Assertions.assertEquals(64, stored.length());
    }

    @Test
    void unconfiguredGoogleVerifierFailsClosedAndDoesNotCreditCoins() throws Exception {
        String token = guest(UUID.randomUUID().toString());
        String authorization = "Bearer " + token;
        String request = "{\"productId\":\"43000000-0000-0000-0000-000000000001\","
                + "\"idempotencyKey\":\"" + UUID.randomUUID() + "\",\"provider\":\"GOOGLE_PLAY\"}";
        UUID orderId = UUID.fromString(json.readTree(mockMvc.perform(post("/api/v1/purchases/orders")
                        .header("Authorization", authorization).contentType(MediaType.APPLICATION_JSON).content(request))
                .andReturn().getResponse().getContentAsString()).path("id").asText());
        mockMvc.perform(post("/api/v1/purchases/orders/" + orderId + "/google-play/verify")
                        .header("Authorization", authorization).contentType(MediaType.APPLICATION_JSON)
                        .content("{\"purchaseToken\":\"untrusted-client-value\"}"))
                .andExpect(status().isServiceUnavailable());
        mockMvc.perform(get("/api/v1/economy/wallet").header("Authorization", authorization))
                .andExpect(status().isOk()).andExpect(jsonPath("$.coins").value(100));
    }

    @Test
    void refundIsIdempotentAndSpentCoinsBecomeDebtBeforeFutureCredits() throws Exception {
        String token = guest(UUID.randomUUID().toString());
        UUID playerId = UUID.fromString(json.readTree(mockMvc.perform(get("/api/auth/me")
                .header("Authorization", "Bearer " + token)).andReturn().getResponse()
                .getContentAsString()).path("id").asText());
        UUID orderId = UUID.randomUUID();
        economy.grantCoins(playerId, 600, "TEST_SETUP", "setup:refund:" + playerId,
                "Test refund balance");
        jdbc.update("""
                insert into purchase_order(id,player_id,product_id,provider,status,idempotency_key,
                price_minor,price_currency,grant_currency,grant_amount,provider_transaction_hash,
                created_at,updated_at,verified_at,fulfilled_at)
                values(?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)
                """, orderId, playerId, UUID.fromString("43000000-0000-0000-0000-000000000001"),
                "RAZORPAY", "FULFILLED", UUID.randomUUID(), 38000, "INR", "COINS", 500,
                PurchaseService.sha256("RAZORPAY:pay_refund_test"), java.sql.Timestamp.from(java.time.Instant.now()),
                java.sql.Timestamp.from(java.time.Instant.now()), java.sql.Timestamp.from(java.time.Instant.now()),
                java.sql.Timestamp.from(java.time.Instant.now()));
        economy.spend(playerId, "COINS", 400, "TEST_SPEND", "spend:" + orderId, "Test spend");

        purchases.refundVerified("RAZORPAY", "pay_refund_test", "event-refund-1");
        purchases.refundVerified("RAZORPAY", "pay_refund_test", "event-refund-1");
        org.junit.jupiter.api.Assertions.assertEquals(0L,
                jdbc.queryForObject("select coin_balance from player_wallet where player_id=?", Long.class, playerId));
        org.junit.jupiter.api.Assertions.assertEquals(200L,
                jdbc.queryForObject("select coin_debt from player_wallet where player_id=?", Long.class, playerId));

        economy.grantCoins(playerId, 100, "REWARDED_AD", "ad:debt", "Rewarded video");
        org.junit.jupiter.api.Assertions.assertEquals(0L,
                jdbc.queryForObject("select coin_balance from player_wallet where player_id=?", Long.class, playerId));
        org.junit.jupiter.api.Assertions.assertEquals(100L,
                jdbc.queryForObject("select coin_debt from player_wallet where player_id=?", Long.class, playerId));
    }

    private String guest(String installationId) throws Exception {
        var response = mockMvc.perform(post("/api/auth/guest").contentType(MediaType.APPLICATION_JSON)
                .content("{\"installationId\":\"" + installationId + "\"}"))
                .andExpect(status().isOk()).andReturn();
        return json.readTree(response.getResponse().getContentAsString()).path("token").asText();
    }
}
