package com.epitomehub.chessverse.progression;

import com.epitomehub.chessverse.auth.PlayerAuthenticationService;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/v1/progression/sprint")
class SprintController {
    private final PlayerAuthenticationService auth;
    private final SprintService service;

    SprintController(PlayerAuthenticationService auth, SprintService service) {
        this.auth = auth;
        this.service = service;
    }

    @GetMapping
    SprintService.Status today(@RequestHeader("Authorization") String authorization) {
        return service.today(auth.requireBearer(authorization).id());
    }

    @PostMapping
    SprintService.Status submit(@RequestHeader("Authorization") String authorization,
                                @RequestBody SprintService.Attempt attempt) {
        return service.submit(auth.requireBearer(authorization).id(), attempt);
    }
}
