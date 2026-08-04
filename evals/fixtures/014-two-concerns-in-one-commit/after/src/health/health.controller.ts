import { Controller, Get } from '@nestjs/common';

@Controller('health')
export class HealthController {
  @Get()
  check(): { status: string; buildSha: string } {
    return { status: 'ok', buildSha: process.env.BUILD_SHA ?? 'unset' };
  }
}
