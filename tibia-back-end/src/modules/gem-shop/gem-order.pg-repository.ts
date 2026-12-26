import type { Db } from "../../database/pool.js";
import type { GemOrder, GemOrderRepository, OrderStatus } from "./gem-order.repository.js";
import type { PixCharge } from "./payment-gateway.js";

/** The product column of an order of gems; the site's own rows have other names. */
const PRODUCT = "gems:";
const GEM_ORDERS = `from home_transaction where product like '${PRODUCT}%'`;
const COLUMNS = `id::int as id, player_id::int as "playerId", product, (extra_data->>'gems')::int as gems, round(amount * 100)::int as cents,
  status, transaction_date as "createdAt", payment_id as "paymentId", payment_code as code, qrcode as "qrCode"`;

type Row = Omit<GemOrder, "pack" | "charge"> & { product: string; paymentId: string | null; code: string | null; qrCode: string | null };

export class PgGemOrderRepository implements GemOrderRepository {
  constructor(private readonly db: Db) {}

  async create({ playerId, pack, gems, cents, createdAt }: Pick<GemOrder, "playerId" | "pack" | "gems" | "cents" | "createdAt">) {
    const { rows } = await this.db.query<{ id: number }>(
      `insert into home_transaction (product, status, amount, transaction_date, vip_days, player_id, email_sent, extra_data, vocation_applied)
       values ($1, 'pending', $2::int / 100.0, $3, 0, $4, false, jsonb_build_object('gems', $5::int), false) returning id::int as id`,
      [PRODUCT + pack, cents, createdAt, playerId, gems]);
    return rows[0]!.id;
  }

  async setCharge(orderId: number, { paymentId, code, qrCode }: PixCharge) {
    await this.db.query("update home_transaction set payment_id = $2, payment_code = $3, qrcode = $4 where id = $1", [orderId, paymentId, code, qrCode]);
  }

  async move(orderId: number, from: OrderStatus[], to: OrderStatus, at: Date) {
    const { rowCount } = await this.db.query(
      `update home_transaction set status = $3::text, payment_date = case when $3::text = 'paid' then $4::timestamptz else payment_date end
        where id = $1 and status = any($2)`, [orderId, from, to, at]);
    return rowCount === 1;
  }

  async find(orderId: number) {
    return this.one("and id = $1", orderId);
  }

  async findByPayment(paymentId: string) {
    return this.one("and payment_id = $1", paymentId);
  }

  async since(playerId: number, from: Date) {
    const { rows } = await this.db.query<Row>(`select ${COLUMNS} ${GEM_ORDERS} and player_id = $1 and transaction_date >= $2 order by id desc`, [playerId, from]);
    return rows.map(orderOf);
  }

  private async one(where: string, value: number | string) {
    const { rows } = await this.db.query<Row>(`select ${COLUMNS} ${GEM_ORDERS} ${where}`, [value]);
    return rows[0] ? orderOf(rows[0]) : null;
  }
}

function orderOf({ product, paymentId, code, qrCode, ...row }: Row): GemOrder {
  return { ...row, pack: product.slice(PRODUCT.length), charge: paymentId && code && qrCode ? { paymentId, code, qrCode } : null };
}
