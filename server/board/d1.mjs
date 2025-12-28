// As much of D1 as the worker uses, on node:sqlite in memory. For test.mjs and local.mjs only.
import { readFileSync } from "node:fs";
import { DatabaseSync } from "node:sqlite";

export const SCHEMA = readFileSync(new URL("./schema.sql", import.meta.url), "utf8");

class Statement {
	constructor(base, sql, values = []) {
		Object.assign(this, { base, sql, values });
	}
	bind(...values) {
		for (const value of values) {
			if (typeof value !== "string" && !Number.isFinite(value)) {
				throw new TypeError(`D1 would not take ${value}`);
			}
		}
		return new Statement(this.base, this.sql, values);
	}
	run() {
		return { success: true, results: this.base.prepare(this.sql).all(...this.values).map((row) => ({ ...row })) };
	}
	async all() {
		return this.run();
	}
	async first() {
		return this.run().results[0] ?? null;
	}
}

export class Lookalike {
	constructor() {
		this.base = new DatabaseSync(":memory:");
		this.base.exec(SCHEMA);
	}
	prepare(sql) {
		return new Statement(this.base, sql);
	}
	// All or nothing, one after the other, as D1 does it.
	async batch(statements) {
		this.base.exec("BEGIN");
		try {
			const results = statements.map((statement) => statement.run());
			this.base.exec("COMMIT");
			return results;
		} catch (error) {
			this.base.exec("ROLLBACK");
			throw error;
		}
	}
}
