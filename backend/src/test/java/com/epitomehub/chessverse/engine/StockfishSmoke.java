package com.epitomehub.chessverse.engine;

import com.epitomehub.chessverse.engine.EngineController.*;
import java.util.concurrent.Executors;

/** Manual integration check against a real engine, without Spring or database access. */
public class StockfishSmoke {
    public static void main(String[] args) throws Exception {
        String fen = "rnbqkbnr/pppppppp/8/8/3P4/8/PPP1PPPP/RNBQKBNR b KQkq d3 0 1";
        StockfishService service = new StockfishService(args[0], 5);
        try {
            for (int i = 0; i < 4; i++) {
                long start = System.nanoTime();
                var response = service.bestMove(new BestMoveRequest(fen, 5));
                long elapsed = (System.nanoTime() - start) / 1_000_000;
                if (!StockfishService.isLegalMove(fen, response.move())) throw new AssertionError(response);
                System.out.println("move ms=" + elapsed + " " + response.move());
                if (i == 1) {
                    start = System.nanoTime();
                    var review = service.reviewMove(new MoveReviewRequest(fen, "d7d5", 5));
                    System.out.println("review ms=" + (System.nanoTime() - start) / 1_000_000);
                    if (!StockfishService.isLegalMove(fen, review.bestMove())) throw new AssertionError(review);
                    var analysis = service.analyze(new AnalyzeRequest(fen, 1));
                    if (!StockfishService.isLegalMove(fen, analysis.bestMove())) throw new AssertionError(analysis);
                }
            }
            try (var executor = Executors.newVirtualThreadPerTaskExecutor()) {
                var other = executor.submit(() -> service.bestMove(new BestMoveRequest(fen, 4)));
                String start = "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1";
                var first = service.bestMove(new BestMoveRequest(start, 5));
                if (!StockfishService.isLegalMove(start, first.move())
                        || !StockfishService.isLegalMove(fen, other.get().move())) throw new AssertionError();
            }
            System.out.println("parallel moves OK");
        } finally {
            service.shutdown();
        }
    }
}
