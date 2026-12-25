import { PAGE_DEFAULT_LIMIT, PAGE_MAX_LIMIT, resolveLimit } from './page.dto';

describe('resolveLimit', () => {
  it('defaults when nothing is asked for', () => {
    expect(resolveLimit(undefined)).toBe(PAGE_DEFAULT_LIMIT);
  });

  it('honours a sensible limit', () => {
    expect(resolveLimit(5)).toBe(5);
    expect(resolveLimit(PAGE_MAX_LIMIT)).toBe(PAGE_MAX_LIMIT);
  });

  it('caps a request that got past the DTO', () => {
    // The DTO refuses anything over the cap with a 400, so this is the second
    // line of defence — for a caller that reaches the service directly.
    expect(resolveLimit(1000)).toBe(PAGE_MAX_LIMIT);
  });

  it('refuses to return nothing', () => {
    expect(resolveLimit(0)).toBe(1);
    expect(resolveLimit(-5)).toBe(1);
  });

  it('truncates a fractional limit', () => {
    expect(resolveLimit(7.9)).toBe(7);
  });
});
