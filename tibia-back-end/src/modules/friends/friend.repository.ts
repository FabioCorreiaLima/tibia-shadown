/** Someone a character is a friend of, asked, or was asked by. */
export interface Friend {
  playerId: number;
  name: string;
  level: number;
  vocation: string | null;
  /** "sent" waits for the other one, "received" waits for this one. */
  status: "friend" | "sent" | "received";
  /** Messages from them not read yet. */
  unread: number;
}

export interface FriendMessage {
  id: number;
  /** Who wrote it. */
  from: number;
  text: string;
  at: Date;
}

/** Friendships (home_friendrelation) and what friends write to each other (home_chatlog). */
export interface FriendRepository {
  findByName(name: string): Promise<number | null>;
  /** Friends first, then the requests, by name. */
  list(playerId: number): Promise<Friend[]>;
  ask(from: number, to: number, at: Date): Promise<void>;
  /** Turns the request into a friendship; false when there was none. */
  accept(from: number, to: number): Promise<boolean>;
  /** Ends a friendship or a request, whoever made it; false when there was none. */
  remove(a: number, b: number): Promise<boolean>;
  areFriends(a: number, b: number): Promise<boolean>;
  /** The last messages between the two, oldest first. */
  messages(a: number, b: number, most: number): Promise<FriendMessage[]>;
  send(from: number, to: number, text: string, at: Date): Promise<void>;
  markRead(reader: number, from: number): Promise<void>;
  countSentSince(playerId: number, since: Date): Promise<number>;
}
