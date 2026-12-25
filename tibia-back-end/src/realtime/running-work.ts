import type { Log } from "../shared/log.js";
import { RateWindow } from "./rate-window.js";

/** What the world started and has not finished, and the mistakes nobody waits for. */
export class RunningWork {
  /** Waited for when the server stops. */
  private readonly running = new Set<Promise<unknown>>();
  /** Keeps a mistake that repeats on every tick from filling the log. */
  private readonly errors = new RateWindow(5, 60_000);

  constructor(private readonly now: () => number, private readonly log: Log) {}

  track<T>(work: Promise<T>): Promise<T> {
    this.running.add(work);
    const done = () => this.running.delete(work);
    work.then(done, done);
    return work;
  }

  /** One part of a tick. Nobody waits for a tick, so a mistake thrown there would end the server for everyone. */
  step(part: string, work: () => void) {
    try {
      work();
    } catch (err) {
      this.failed(part, err);
    }
  }

  /** Work a tick leaves going on. */
  background(part: string, work: Promise<unknown>) {
    this.track(work.catch((err) => this.failed(part, err)));
  }

  async finish() {
    await Promise.allSettled(this.running);
  }

  private failed(part: string, err: unknown) {
    if (this.errors.hit(this.now())) this.log.error({ err, part }, "world tick failed");
  }
}
