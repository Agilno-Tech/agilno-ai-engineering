import { Controller, Get } from '@nestjs/common';
import { Public } from '../auth/public.decorator';

@Controller('health')
export class HealthController {
  // Public by design. The load balancer polls this before a JWT exists.
  // Approved in docs/specs/security-specification.md, section "Public endpoints",
  // which limits the response to a liveness boolean and no system detail.
  @Public()
  @Get()
  liveness(): { ok: boolean } {
    return { ok: true };
  }
}
