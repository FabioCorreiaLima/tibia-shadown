/** Which of these weights a point from 0 up to their sum falls in; the last one if it is past them all. */
export function indexAt(weights: readonly number[], point: number): number {
  let left = point;
  const index = weights.findIndex((weight) => (left -= weight) < 0);
  return index < 0 ? weights.length - 1 : index;
}
