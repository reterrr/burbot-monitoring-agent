export const ordered = <T extends { order: number }>(
  items: readonly T[],
): T[] => [...items].sort((a, b) => a.order - b.order);
