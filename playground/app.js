import * as toon4 from "./toon4.mjs";

const inventory = {
  items: [
    { sku: "KB-01", product_name: "Keyboard", warehouse: "SZ", available_units: 3, reorder_point: 5 },
    { sku: "MS-02", product_name: "Mouse", warehouse: "SZ", available_units: 20, reorder_point: 5 },
    { sku: "CB-03", product_name: "USB-C cable", warehouse: "GZ", available_units: 2, reorder_point: 8 },
    { sku: "HP-04", product_name: "Headphones", warehouse: "GZ", available_units: 9, reorder_point: 6 },
    { sku: "CH-05", product_name: "Charger", warehouse: "SZ", available_units: 6, reorder_point: 6 },
    { sku: "ST-06", product_name: "Laptop stand", warehouse: "BJ", available_units: 8, reorder_point: 4 },
  ],
};

const users = {
  users: {
    ada: { name: "Ada", geo: { lat: 22.54, lon: 114.06 }, score: 98 },
    lin: { name: "Lin", geo: { lat: 23.13, lon: 113.26 }, score: 95 },
    kai: { name: "Kai", geo: { lat: 39.9, lon: 116.4 }, score: 91 },
  },
};

const orders = {
  orders: [
    {
      id: "A101",
      shipping: { address: { city: "Shenzhen" }, tracking: { carrier: "SF" } },
      lines: [{ sku: "KB-01", qty: 1 }],
    },
    {
      id: "A102",
      discount: { code: "NOV", applied: true },
      pickup: { location: { code: "GZ" } },
    },
    {
      id: "A103",
      refund: { reason: { code: "DAMAGED" }, amount: 49 },
      notes: ["Return requested"],
    },
    {
      id: "A104",
      status: "pending",
      customer: { contact: { region: "BJ" } },
    },
  ],
};

const samples = {
  encode: [
    ["仓库库存表（推荐 TOON）", JSON.stringify(inventory, null, 2)],
    ["TOON 4.4 键控表格 + 嵌套字段", JSON.stringify(users, null, 2)],
    ["异构嵌套订单（建议保留 JSON）", JSON.stringify(orders, null, 2)],
  ],
  decode: [
    ["正常 TOON 4.4 键控表格", "users[3:]{name,geo{lat,lon},score}:\n  ada: Ada,22.54,114.06,98\n  lin: Lin,23.13,113.26,95\n  kai: Kai,39.9,116.4,91"],
    ["错误样例：行宽不匹配 (E_WIDTH)", "users[2:]{a,b}:\n  alice: 1,2\n  bob: 3"],
    ["错误样例：缩进含 Tab (E_INDENT)", "a:\n\tb: 1"],
    ["§14.4 非严格恢复样例", "tags[5]: a,b,c"],
  ],
};

const byId = (id) => document.getElementById(id);
const source = byId("source");
const output = byId("output");
const status = byId("output-status");
const copy = byId("copy");
const delimiter = byId("delimiter");
const indent = byId("indent");
const strict = byId("strict");
const diagnostic = byId("diagnostic");
const analysis = byId("analysis");
const modeButtons = document.querySelectorAll("[data-mode]");

const drafts = {
  encode: { text: samples.encode[0][1], indent: "2" },
  decode: { text: samples.decode[0][1], indent: "2" },
};
let mode = "encode";
let updateTimer;

const formatRows = [
  ["prettyJson", "Pretty JSON"],
  ["compactJson", "Compact JSON"],
  ["toonComma", "TOON (comma)"],
  ["toonTab", "TOON (tab)"],
  ["toonPipe", "TOON (pipe)"],
].map(([key, label]) => {
  const row = byId("format-row").content.firstElementChild.cloneNode(true);
  row.querySelector(".format-name").textContent = label;
  byId("format-rows").append(row);
  return [key, row];
});

function renderAnalysis(report) {
  const verdict = byId("verdict");
  verdict.textContent = report.verdict;
  verdict.dataset.kind = report.verdict;
  byId("verdict-reason").textContent = report.reason;

  const maxTokens = Math.max(1, ...Object.values(report.formats).map((format) => format.estimatedTokens));
  const baseline = report.formats.compactJson.estimatedTokens / maxTokens * 100;
  byId("format-rows").style.setProperty("--compact-position", `${baseline}%`);

  for (const [key, row] of formatRows) {
    const format = report.formats[key];
    const delta = format.deltaVsCompactPct;
    row.classList.toggle("is-best", format.name === report.bestDelimiter);
    row.querySelector(".format-fill").style.width = `${format.estimatedTokens / maxTokens * 100}%`;
    row.querySelector(".format-tokens").textContent = `~${format.estimatedTokens} tok`;
    row.querySelector(".format-bytes").textContent = `${format.utf8Bytes} B`;
    const deltaLabel = row.querySelector(".format-delta");
    deltaLabel.textContent = `${delta > 0 ? "+" : ""}${delta.toFixed(1)}%`;
    deltaLabel.dataset.trend = delta < 0 ? "savings" : delta > 0 ? "increase" : "flat";
  }

  byId("coverage-value").textContent = `${report.tabularCoveragePct.toFixed(1)}%`;
  byId("coverage-meter").value = report.tabularCoveragePct;
  byId("coverage-count").textContent =
    `${report.tabularItems} / ${report.tabularItems + report.nonTabularItems} 项 · ${report.arrayTabularBlocks} 个数组表格 · ${report.keyedTabularBlocks} 个键控表格`;
  const fallbacks = report.fallbacks.map(({ path, itemCount, explanation }) => {
    const item = document.createElement("li");
    const code = document.createElement("code");
    code.textContent = path;
    const reason = document.createElement("p");
    reason.textContent = `${itemCount} 项 · ${explanation}`;
    item.append(code, reason);
    return item;
  });
  byId("fallbacks").replaceChildren(...fallbacks);
  byId("fallback-empty").hidden = fallbacks.length > 0;
}

function renderError(result) {
  byId("error-code").textContent = result.code ?? "JSON";
  byId("error-location").textContent = result.line > 0
    ? `第 ${result.line} 行 · 第 ${result.column} 列`
    : "";
  byId("error-message").textContent = result.error;
  const excerpt = byId("error-excerpt");
  excerpt.textContent = result.formatted?.split("\n").slice(1).join("\n") ?? "";
  excerpt.hidden = !excerpt.textContent;
  status.textContent = result.code ? `解码失败 · ${result.code}` : "JSON 转换失败";
}

function refresh() {
  clearTimeout(updateTimer);
  const encoding = mode === "encode";
  const result = JSON.parse(encoding
    ? toon4.encode_json(source.value, delimiter.value, delimiter.value === "auto", Number(indent.value))
    : toon4.decode_toon(source.value, Number(indent.value), strict.getAttribute("aria-checked") === "true"));

  const text = result.ok ? (encoding ? result.toon : result.json) : "";
  output.textContent = text;
  output.hidden = !result.ok;
  copy.disabled = !text;
  diagnostic.hidden = result.ok;
  analysis.hidden = !encoding || !result.ok;

  if (!result.ok) {
    renderError(result);
    return;
  }

  const lineCount = text ? text.split("\n").length : 0;
  const details = encoding ? `分隔符 ${result.delimiter}` : "解码成功";
  status.textContent = `${details} · ${lineCount} 行`;
  if (encoding) renderAnalysis(result.report);
}

function selectMode(nextMode) {
  drafts[mode] = { text: source.value, indent: indent.value };
  mode = nextMode;
  for (const button of modeButtons) {
    button.setAttribute("aria-pressed", button.dataset.mode === mode);
  }
  const encoding = mode === "encode";
  byId("input-title").textContent = encoding ? "JSON 输入" : "TOON 输入";
  byId("output-title").textContent = encoding ? "TOON 输出" : "JSON 输出";
  byId("delimiter-control").hidden = !encoding;
  strict.hidden = encoding;
  source.value = drafts[mode].text;
  indent.value = drafts[mode].indent;

  const buttons = samples[mode].map(([label, text]) => {
    const button = document.createElement("button");
    button.type = "button";
    button.textContent = label;
    button.addEventListener("click", () => {
      source.value = text;
      indent.value = "2";
      refresh();
    });
    return button;
  });
  byId("samples").replaceChildren(...buttons);
  refresh();
}

for (const button of modeButtons) {
  button.addEventListener("click", () => {
    if (mode !== button.dataset.mode) selectMode(button.dataset.mode);
  });
}

source.addEventListener("input", () => {
  copy.disabled = true;
  clearTimeout(updateTimer);
  updateTimer = setTimeout(refresh, 120);
});
delimiter.addEventListener("change", refresh);
indent.addEventListener("change", refresh);
strict.addEventListener("click", () => {
  const enabled = strict.getAttribute("aria-checked") !== "true";
  strict.setAttribute("aria-checked", enabled);
  byId("strict-label").textContent = enabled ? "Strict" : "Non-Strict";
  refresh();
});
copy.addEventListener("click", async () => {
  const text = output.textContent;
  const previousStatus = status.textContent;
  let feedback;
  try {
    await navigator.clipboard.writeText(text);
    feedback = "已复制输出";
  } catch {
    feedback = "复制失败，请在输出区选中文本后复制";
  }
  if (output.textContent === text && status.textContent === previousStatus) {
    status.textContent = feedback;
  }
});

byId("version").textContent = `v${toon4.version()}`;
byId("version").hidden = false;
source.value = drafts.encode.text;
selectMode("encode");
byId("workbench").hidden = false;
byId("load-status").hidden = true;
