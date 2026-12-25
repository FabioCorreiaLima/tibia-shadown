import type { PublicPlayer, ServerMessage } from "./protocol.js";
import { publicView, type Connection, type Session } from "./session.js";

/** Everyone online and the room each one is in: who sees whom and who hears what. */
export class Rooms {
  private readonly sessions = new Map<number, Session>();
  /** The rooms where someone moved since the last positions were sent. */
  private readonly movedIn = new Set<string>();

  get(playerId: number) {
    return this.sessions.get(playerId);
  }

  everyone(): Session[] {
    return [...this.sessions.values()];
  }

  in(room: string): Session[] {
    return this.everyone().filter((s) => s.room === room);
  }

  /** False once this session left or was replaced, for work that waited on the database. */
  isHere(s: Session) {
    return this.sessions.get(s.id) === s;
  }

  isConnected(playerId: number, conn: Connection) {
    return this.sessions.get(playerId)?.conn === conn;
  }

  /** How many are in each room. */
  count(): { online: number; rooms: Record<string, number> } {
    const rooms: Record<string, number> = {};
    for (const s of this.sessions.values()) rooms[s.room] = (rooms[s.room] ?? 0) + 1;
    return { online: this.sessions.size, rooms };
  }

  add(s: Session) {
    this.sessions.set(s.id, s);
  }

  remove(s: Session) {
    this.sessions.delete(s.id);
  }

  clear() {
    this.sessions.clear();
  }

  // --- Who sees whom --------------------------------------------------------

  /** The others this character sees in its room. */
  others(s: Session): PublicPlayer[] {
    return this.in(s.room).filter((o) => o !== s && !o.away).map(publicView);
  }

  /** Tells the room this character is there now, unless it is away. */
  showArrival(s: Session) {
    if (!s.away) this.broadcast(s.room, { t: "joined", player: publicView(s) }, s.id);
  }

  showDeparture(s: Session) {
    this.broadcast(s.room, { t: "left", id: s.id }, s.id);
  }

  /** This character moved: its room hears about it with the next positions. */
  moved(s: Session) {
    this.movedIn.add(s.room);
  }

  /** Sends a room the latest positions of everyone in it, when they changed. */
  sendPositions(room: string) {
    const here = this.in(room);
    const moved = this.movedIn.delete(room);
    if (here.length < 2 || (!moved && !here.some((s) => s.missedState))) return;
    // Each character becomes text once; what each one receives only leaves themselves out.
    const views = here.filter((s) => !s.away).map((s) => ({ id: s.id, text: JSON.stringify(publicView(s)) }));
    here.forEach((s) => {
      if (!moved && !s.missedState) return;
      const players = views.filter((v) => v.id !== s.id).map((v) => v.text).join(",");
      s.missedState = !s.conn.sendText(`{"t":"state","players":[${players}]}`, true);
    });
  }

  // --- Messages -------------------------------------------------------------

  broadcast(room: string, message: ServerMessage, exceptId?: number) {
    this.sendTo(this.in(room).filter((o) => o.id !== exceptId), message);
  }

  sendTo(sessions: Session[], message: ServerMessage) {
    if (sessions.length === 0) return;
    const text = JSON.stringify(message);
    for (const s of sessions) s.conn.sendText(text);
  }
}
