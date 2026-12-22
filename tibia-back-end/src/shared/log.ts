/** Where services report failures the player is not told about. */
export interface Log {
  error(data: object, message: string): void;
}

/** One JSON line per failure, like Fastify's own logs. */
export const consoleLog: Log = {
  error(data, message) {
    const { err, ...rest } = data as { err?: unknown };
    const detail = err instanceof Error ? { err: { type: err.name, message: err.message, stack: err.stack } } : err === undefined ? {} : { err };
    console.error(JSON.stringify({ level: 50, time: Date.now(), ...rest, ...detail, msg: message }));
  },
};

export const silentLog: Log = { error: () => {} };
