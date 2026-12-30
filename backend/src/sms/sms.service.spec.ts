import { SmsService } from './sms.service';
import type { CreateForwardedSmsDto } from './dto/sms.dto';

/**
 * Saving one forwarded-SMS record.
 *
 * A message captured under the "ask first" mode is written twice: once as
 * `pendingApproval`, and again as `parsed` with its transaction id when the
 * person approves it (audit M14). A plain `create` would be a
 * unique-constraint error the second time, and Prisma's `upsert` selects by
 * the primary key alone -- which would let a caller who guessed another
 * account's record id overwrite it.
 */
describe('SmsService.save', () => {
  const dto = (
    overrides: Partial<CreateForwardedSmsDto> = {},
  ): CreateForwardedSmsDto =>
    ({
      id: '550e8400-e29b-41d4-a716-446655440000',
      rawText: 'HBL: Rs. 1,250.50 debited',
      status: 'pendingApproval',
      merchantName: 'Imtiaz',
      amountMinor: 125050,
      category: 'Groceries',
      isIncome: false,
      dateTime: '2026-12-24T09:30:00.000Z',
      ...overrides,
    }) as CreateForwardedSmsDto;

  const build = (updatedCount: number) => {
    const updateMany = jest.fn().mockResolvedValue({ count: updatedCount });
    const create = jest.fn().mockResolvedValue({ id: 'created' });
    const findUniqueOrThrow = jest.fn().mockResolvedValue({ id: 'updated' });
    const prisma = {
      forwardedSms: { updateMany, create, findUniqueOrThrow },
    };
    return {
      service: new SmsService(prisma as never),
      updateMany,
      create,
      findUniqueOrThrow,
    };
  };

  it('creates a record this user does not have yet', async () => {
    const { service, create, updateMany } = build(0);

    await service.save('user-1', dto());

    expect(updateMany).toHaveBeenCalledTimes(1);
    expect(create).toHaveBeenCalledTimes(1);
    expect(create.mock.calls[0][0].data).toMatchObject({
      id: '550e8400-e29b-41d4-a716-446655440000',
      userId: 'user-1',
      status: 'pendingApproval',
    });
  });

  it('replaces the record on a second write rather than failing', async () => {
    const { service, create, findUniqueOrThrow } = build(1);

    await service.save(
      'user-1',
      dto({ status: 'parsed', transactionId: 'tx_550e8400' }),
    );

    // Approving a held message writes the same id again.
    expect(create).not.toHaveBeenCalled();
    expect(findUniqueOrThrow).toHaveBeenCalledTimes(1);
  });

  it('only ever touches the caller\'s own record', async () => {
    const { service, updateMany } = build(1);

    await service.save('user-1', dto());

    // Scoped to both, so guessing another account's record id achieves
    // nothing. Prisma's upsert, which selects on the primary key alone,
    // would not have this property.
    expect(updateMany.mock.calls[0][0].where).toEqual({
      id: '550e8400-e29b-41d4-a716-446655440000',
      userId: 'user-1',
    });
  });

  it('keeps the amount in minor units, as BigInt', async () => {
    const { service, create } = build(0);

    await service.save('user-1', dto({ amountMinor: 125050 }));

    expect(create.mock.calls[0][0].data.amountMinor).toEqual(BigInt(125050));
  });

  it('stores no amount when the message had none', async () => {
    const { service, create } = build(0);

    await service.save('user-1', dto({ amountMinor: undefined }));

    expect(create.mock.calls[0][0].data.amountMinor).toBeNull();
  });
});
