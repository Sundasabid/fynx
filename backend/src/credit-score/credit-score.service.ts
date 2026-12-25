import { Injectable } from '@nestjs/common';
import { CreditScoreSnapshot } from '@prisma/client';
import { PrismaService } from '../prisma/prisma.service';
import { ReferralConsentDto, SaveSnapshotDto } from './dto/credit-score.dto';

@Injectable()
export class CreditScoreService {
  constructor(private readonly prisma: PrismaService) {}

  /**
   * One snapshot per month, upserted.
   *
   * The score itself is still calculated in the app
   * (`lib/domain/usecases/credit_score/`); only the monthly record of it
   * lives here. Moving the calculation server-side is worth doing — it is a
   * pile of aggregates running on the UI isolate (audit M8) — but it is not
   * needed for the backend swap, so it is not done yet.
   */
  save(
    userId: string,
    monthKey: string,
    dto: SaveSnapshotDto,
  ): Promise<CreditScoreSnapshot> {
    return this.prisma.creditScoreSnapshot.upsert({
      where: { userId_monthKey: { userId, monthKey } },
      create: {
        userId,
        monthKey,
        overallScore: dto.overallScore,
        savedAt: new Date(dto.savedAt),
      },
      update: {
        overallScore: dto.overallScore,
        savedAt: new Date(dto.savedAt),
      },
    });
  }

  /** The most recent `months` snapshots, newest first. */
  recent(userId: string, months: number): Promise<CreditScoreSnapshot[]> {
    return this.prisma.creditScoreSnapshot.findMany({
      where: { userId },
      orderBy: { monthKey: 'desc' },
      take: months,
    });
  }

  /**
   * Records that the user agreed to be referred to a lender at this score.
   *
   * Kept as a snapshot plus a consent record rather than a flag, because what
   * matters later is what they consented to and when, not just that they did.
   */
  async saveReferralConsent(
    userId: string,
    dto: ReferralConsentDto,
  ): Promise<void> {
    const monthKey = new Date().toISOString().slice(0, 7);

    await this.prisma.creditScoreSnapshot.upsert({
      where: { userId_monthKey: { userId, monthKey } },
      create: {
        userId,
        monthKey,
        overallScore: dto.score,
        savedAt: new Date(),
      },
      update: { overallScore: dto.score, savedAt: new Date() },
    });

    // TODO(referrals): write the consent itself once there is a lender
    // integration to consent *to*. Storing a band and a date without that is
    // keeping personal data for no current purpose.
  }
}
