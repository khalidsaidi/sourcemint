"use strict";

const SELECTOR = {
  armedAt: "0x8f9373cf", brokenAt: "0xb0a5ffde", brokenAtBlock: "0x2b96562a", balanceOf: "0x70a08231",
  totalSupply: "0x18160ddd", seed: "0x7d94792a", bitcoinHeight: "0x72b2f656", baitAddress: "0x050d716b",
};
const QDAY_TOPIC = "0xfd1e205f6c38ef7508f11cfbe44d2467d15edf77d8aaab387595856ea7b58da1";
const BAIT_AMOUNT = 890000n * 10n ** 18n;
const TIMEOUT_MS = 8000;
const MAX_BLOCK_AGE_S = 900;
const REFRESH_MS = 60000;

const HEADLINE = {
  unarmed: ["Not", "armed."],
  still: ["Still", "here."],
  qday: ["Q-Day."],
  lost: ["Signal", "lost."],
};
const LINE = {
  unarmed: ["The trap is built.", "The bait isn’t in it yet."],
  still: ["890,000 coins.", "No owner.", "One thief: a quantum computer."],
  qday: ["The lock opened.", "The bait is gone."],
  lost: ["The chain isn’t answering.", "That tells you nothing either way."],
};

// The old homepage lives at /about now. Send its section links there (the ledger cites one).
if (["purpose", "contracts", "treasury", "roadmap", "contact"].includes(location.hash.slice(1))) {
  location.replace("about/" + location.hash);
}

const params = new URLSearchParams(location.search);
const network = params.get("network") === "sepolia" ? "sepolia" : "base";
const config = window.BAIT_CONFIG[network];
const preview = Object.hasOwn(HEADLINE, params.get("preview") ?? "") ? params.get("preview") : null;
const $ = (id) => document.getElementById(id);

// --- reading the chain ---

async function rpc(url, method, args) {
  const res = await fetch(url, {
    method: "POST",
    headers: { "content-type": "application/json" },
    body: JSON.stringify({ jsonrpc: "2.0", id: 1, method, params: args }),
    signal: AbortSignal.timeout(TIMEOUT_MS),
  });
  const body = await res.json();
  if (body.error || body.result == null) throw new Error(body.error?.message ?? "empty result");
  return body.result;
}

async function readWord(url, to, data, block) {
  const out = await rpc(url, "eth_call", [{ to, data }, block]);
  if (!/^0x[0-9a-f]{64}$/i.test(out)) throw new Error("not a contract value");
  return BigInt(out);
}

// Everything comes from one recent block on one node, or it does not count.
async function readFrom(url) {
  const [chainId, head] = await Promise.all([
    rpc(url, "eth_chainId", []),
    rpc(url, "eth_getBlockByNumber", ["latest", false]),
  ]);
  if (Number(chainId) !== config.chainId) throw new Error("wrong chain");
  const now = Number(head.timestamp);
  if (Math.abs(Date.now() / 1000 - now) > MAX_BLOCK_AGE_S) throw new Error("stale node");

  if (!config.bait) {
    await readWord(url, config.token, SELECTOR.totalSupply, head.number);
    return { state: "unarmed", balance: 0n, now };
  }

  const get = (name) => readWord(url, config.bait, SELECTOR[name], head.number);
  const holder = config.bait.slice(2).toLowerCase().padStart(64, "0");
  const [armedAt, brokenAt, brokenAtBlock, balance] = await Promise.all([
    get("armedAt"), get("brokenAt"), get("brokenAtBlock"),
    readWord(url, config.token, SELECTOR.balanceOf + holder, head.number),
  ]);

  let state;
  if (brokenAt > 0n) state = "qday";
  else if (armedAt === 0n) state = "unarmed";
  else if (balance >= BAIT_AMOUNT) state = "still";
  else throw new Error("armed but short of bait: this should be impossible");
  return { state, armedAt: Number(armedAt), brokenAt: Number(brokenAt), brokenAtBlock, balance, now, url };
}

// Two nodes must agree before the page says anything. No single node can fake a state.
async function readChain() {
  const results = await Promise.allSettled(config.rpcs.map(readFrom));
  const good = results.filter((r) => r.status === "fulfilled").map((r) => r.value);
  if (good.length < 2 || good.some((r) => r.state !== good[0].state)) return { state: "lost" };
  return good[0];
}

async function findClaim(read) {
  const block = "0x" + read.brokenAtBlock.toString(16);
  for (const url of config.rpcs) {
    try {
      const logs = await rpc(url, "eth_getLogs", [
        { address: config.bait, topics: [QDAY_TOPIC], fromBlock: block, toBlock: block },
      ]);
      if (logs.length) return logs[0].transactionHash;
    } catch { /* try the next node */ }
  }
  return null;
}

async function readKey() {
  for (const url of config.rpcs) {
    try {
      const [seed, height, address] = await Promise.all(
        ["seed", "bitcoinHeight", "baitAddress"].map((n) => readWord(url, config.bait, SELECTOR[n], "latest")),
      );
      const hex = (v, digits) => v.toString(16).padStart(digits, "0");
      return { seed: hex(seed, 64), height: height.toString(), address: "0x" + hex(address, 40) };
    } catch { /* try the next node */ }
  }
  return null;
}

// --- drawing ---

function facts(target, rows) {
  target.replaceChildren(...rows.map(([label, value, href]) => {
    const row = document.createElement("div");
    const dt = document.createElement("dt");
    const dd = document.createElement("dd");
    dt.textContent = label;
    if (href) {
      const a = document.createElement("a");
      a.href = href;
      a.textContent = value;
      dd.append(a);
    } else dd.textContent = value;
    row.append(dt, dd);
    return row;
  }));
}

const coins = (wei) => (wei / 10n ** 18n).toLocaleString("en-US") + " SRCMNT";
const utc = (seconds) => new Date(seconds * 1000).toISOString().slice(0, 19).replace("T", " ") + " UTC";

// Each piece stays whole when the line wraps.
function spans(target, pieces) {
  target.replaceChildren(...pieces.flatMap((text, i) => {
    const span = document.createElement("span");
    span.textContent = text;
    return i ? [" ", span] : [span];
  }));
}

function show(read) {
  const { state } = read;
  const root = document.documentElement;
  if (root.dataset.state !== state) {
    root.dataset.state = state;
    spans($("headline"), HEADLINE[state]);
    if (state === "qday") {
      $("caption").textContent = "Each bar was one bit. The lock is open.";
      $("record").hidden = true;
      $("bars").setAttribute("aria-label", "256 vertical bars, one for each bit of the key. All are filled.");
    }
    document.querySelector('meta[name="theme-color"]').content = state === "qday" ? "#0B0B0B" : "#FFC400";
  }
  const loaded = state === "unarmed" && read.balance >= BAIT_AMOUNT;
  spans($("line"), loaded ? ["The bait is in.", "The clock hasn’t started."] : LINE[state]);
  if (state === "lost") facts($("facts"), [["Last try", utc(Date.now() / 1000)]]);
  if (state === "unarmed") facts($("facts"), [["In the trap", coins(read.balance)]]);
  if (state === "still") {
    const days = Math.max(0, Math.floor((read.now - read.armedAt) / 86400));
    const where = config.bait && !preview ? `${config.explorer}/address/${config.bait}` : null;
    facts($("facts"), [["In the trap", coins(read.balance), where], ["Days survived", days.toLocaleString("en-US")]]);
  }
  if (state === "qday") {
    const tx = read.tx;
    facts($("facts"), [
      ["Claimed", utc(read.brokenAt)],
      ["Transaction", tx ?? `in block ${read.brokenAtBlock}`, tx && !preview ? `${config.explorer}/tx/${tx}` : null],
    ]);
  }
}

function drawBars() {
  for (let i = 0; i < 256; i++) {
    const bar = document.createElement("i");
    if (i < 15) bar.className = "filled";
    bar.style.setProperty("--i", i);
    $("bars").append(bar);
  }
}

function drawTag() {
  const text = preview
    ? "SIMULATION. Not a real reading."
    : network === "sepolia" ? "REHEARSAL. Sepolia test coins." : null;
  if (!text) return;
  const back = document.createElement("a");
  back.href = location.pathname;
  back.textContent = "Show the real one";
  $("tag").append(text, " ", back);
  $("tag").hidden = false;
  new ResizeObserver(() => {
    document.documentElement.style.setProperty("--tag", `${$("tag").offsetHeight}px`);
  }).observe($("tag"));
}

function drawKey(key) {
  if (key) {
    facts($("key"), [
      ["Bitcoin block", key.height, `https://mempool.space/block/${key.seed}`],
      ["Its hash", key.seed],
      ["Key address", key.address, `${config.explorer}/address/${key.address}`],
    ]);
    $("command").textContent =
      `git clone https://github.com/khalidsaidi/sourcemint\ncd sourcemint\npython3 script/verify_key.py ${key.height} \\\n  --contract ${config.bait} \\\n  --rpc ${config.rpcs[0]}`;
  } else {
    facts($("key"), [["Key", config.bait ? "could not be read just now" : "not made yet"]]);
    $("command").textContent = "python3 script/verify_key.py <bitcoin block height>";
  }
}

const SIMULATED = {
  unarmed: () => ({ balance: 0n }),
  still: () => ({ balance: BAIT_AMOUNT, now: 412 * 86400, armedAt: 0 }),
  qday: () => ({ brokenAt: Date.now() / 1000, tx: "0x" + "0".repeat(64) }),
  lost: () => ({}),
};

async function refresh() {
  const read = await readChain();
  if (read.state === "qday") read.tx = await findClaim(read);
  show(read);
}

drawBars();
drawTag();
drawKey(null);
document.documentElement.classList.add("shut");
if (preview) show({ state: preview, ...SIMULATED[preview]() });
else {
  refresh();
  setInterval(refresh, REFRESH_MS);
}
if (config.bait) readKey().then(drawKey);
