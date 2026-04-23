const deviceCount = document.querySelector("#device-count");
const runningCount = document.querySelector("#running-count");
const deviceList = document.querySelector("#device-list");
const runningList = document.querySelector("#running-list");
const toolGrid = document.querySelector("#tool-grid");
const log = document.querySelector("#log");
const adbPill = document.querySelector("#adb-pill");
const refreshButton = document.querySelector("#refresh-button");
const stopButton = document.querySelector("#stop-button");
const actionBanner = document.querySelector("#action-banner");
const stopModeInputs = document.querySelectorAll('input[name="stop-mode"]');

const sequenceCyclesInput = document.querySelector("#sequence-cycles");
const sequenceStepStopSelect = document.querySelector("#sequence-step-stop");
const sequenceStepsContainer = document.querySelector("#sequence-steps");
const sequenceAddStepButton = document.querySelector("#sequence-add-step");
const sequenceStartButton = document.querySelector("#sequence-start");
const sequenceStopButton = document.querySelector("#sequence-stop");
const sequenceStatus = document.querySelector("#sequence-status");

const state = {
  tools: [],
  runningKeys: new Set(),
  startingKeys: new Set(),
  toolNodes: new Map(),
  sequenceTools: [],
  sequenceRunning: false,
};

function addLog(message) {
  const item = document.createElement("div");
  item.className = "log-item";

  const time = document.createElement("div");
  time.className = "log-time";
  time.textContent = new Date().toLocaleTimeString();

  const text = document.createElement("div");
  text.className = "log-text";
  text.textContent = message;

  item.append(time, text);
  log.prepend(item);

  while (log.children.length > 10) {
    log.removeChild(log.lastChild);
  }
}

function createEmptyState(text) {
  const div = document.createElement("div");
  div.className = "empty-state";
  div.textContent = text;
  return div;
}

function showBanner(message, isError = false) {
  actionBanner.textContent = message;
  actionBanner.classList.remove("hidden", "error");
  if (isError) {
    actionBanner.classList.add("error");
  }
}

function renderDevices(devices) {
  deviceList.innerHTML = "";
  deviceCount.textContent = `${devices.length} 台设备`;

  if (!devices.length) {
    adbPill.textContent = "未连接";
    adbPill.className = "pill offline";
    deviceList.append(createEmptyState("当前没有检测到已连接且可用的 ADB 设备。"));
    return;
  }

  adbPill.textContent = "已连接";
  adbPill.className = "pill online";

  devices.forEach((device) => {
    const card = document.createElement("div");
    card.className = "device-card";

    const top = document.createElement("div");
    top.className = "device-top";

    const title = document.createElement("div");
    title.className = "device-title";
    title.textContent = device.model || device.serial;

    const stateText = document.createElement("div");
    stateText.className = "pill " + (device.state === "device" ? "online" : "offline");
    stateText.textContent = device.state === "device" ? "可用" : device.state;

    const meta = document.createElement("div");
    meta.className = "device-meta";
    meta.textContent = `序列号：${device.serial}`;

    top.append(title, stateText);
    card.append(top, meta);
    deviceList.append(card);
  });
}

function renderRunning(running) {
  runningList.innerHTML = "";
  runningCount.textContent = `${running.length} 个任务`;
  state.runningKeys = new Set(running.map((item) => item.key));
  state.runningKeys.forEach((key) => state.startingKeys.delete(key));

  if (!running.length) {
    runningList.append(createEmptyState("当前没有自动化脚本在运行。"));
    return;
  }

  running.forEach((item) => {
    const card = document.createElement("div");
    card.className = "running-item";

    const top = document.createElement("div");
    top.className = "running-top";

    const title = document.createElement("div");
    title.className = "running-title";
    title.textContent = `${item.label} · PID ${item.pid}`;

    const tag = document.createElement("div");
    tag.className = "pill online";
    tag.textContent = "运行中";

    const command = document.createElement("div");
    command.className = "running-command";
    command.textContent = item.command;

    top.append(title, tag);
    card.append(top, command);
    runningList.append(card);
  });
}

function buildConfigPanel(tool, inputs) {
  const panel = document.createElement("div");
  panel.className = "tool-config-panel hidden";

  const options = Array.isArray(tool.options) ? tool.options : [];
  if (!options.length) {
    const empty = document.createElement("div");
    empty.className = "tool-config-empty";
    empty.textContent = "该工具没有可配置参数。";
    panel.append(empty);
    return panel;
  }

  const grid = document.createElement("div");
  grid.className = "tool-config-grid";

  options.forEach((option) => {
    const label = document.createElement("label");
    label.className = "tool-config-item";

    const name = document.createElement("span");
    name.className = "tool-config-label";
    name.textContent = option.label || option.name;

    const input = document.createElement("input");
    input.className = "tool-config-input";
    input.type = option.type === "number" ? "number" : "text";
    input.name = option.name;
    input.value = option.default ?? "";
    if (option.min !== undefined) {
      input.min = option.min;
    }
    if (option.max !== undefined) {
      input.max = option.max;
    }
    if (option.step !== undefined) {
      input.step = option.step;
    }

    label.append(name, input);
    grid.append(label);
    inputs.set(option.name, input);
  });

  panel.append(grid);
  return panel;
}

function renderTools(tools) {
  state.tools = tools;

  if (!state.toolNodes.size) {
    toolGrid.innerHTML = "";
  }

  tools.forEach((tool) => {
    if (state.toolNodes.has(tool.key)) {
      updateToolCard(tool);
      return;
    }

    const card = document.createElement("article");
    card.className = "tool-card";
    card.dataset.toolKey = tool.key;

    const body = document.createElement("div");

    const kicker = document.createElement("div");
    kicker.className = "panel-kicker";
    kicker.textContent = "可执行操作";

    const title = document.createElement("h3");
    title.textContent = tool.label;

    const detail = document.createElement("p");
    detail.textContent = tool.detail;

    const stateText = document.createElement("div");
    stateText.className = "tool-state";
    stateText.innerHTML = '<span class="tool-state-dot"></span><span>待启动</span>';

    body.append(kicker, title, detail, stateText);

    const inputs = new Map();
    const configPanel = buildConfigPanel(tool, inputs);

    const actions = document.createElement("div");
    actions.className = "tool-actions";

    const button = document.createElement("button");
    button.className = "tool-action";
    button.type = "button";

    const configButton = document.createElement("button");
    configButton.className = "tool-config-toggle";
    configButton.type = "button";

    const hasOptions = Array.isArray(tool.options) && tool.options.length > 0;
    configButton.textContent = hasOptions ? "参数" : "无参数";
    configButton.disabled = !hasOptions;
    configButton.addEventListener("click", () => {
      if (!hasOptions) {
        return;
      }
      configPanel.classList.toggle("hidden");
      configButton.textContent = configPanel.classList.contains("hidden") ? "参数" : "收起";
    });

    button.addEventListener("click", async () => {
      if (state.runningKeys.has(tool.key) || state.startingKeys.has(tool.key)) {
        return;
      }

      const options = {};
      inputs.forEach((input, name) => {
        options[name] = input.value;
      });

      state.startingKeys.add(tool.key);
      updateToolCard(tool);
      showBanner(`正在启动：${tool.label}...`);

      try {
        const response = await fetch("/api/start", {
          method: "POST",
          headers: { "Content-Type": "application/json" },
          body: JSON.stringify({ tool: tool.key, options }),
        });
        const result = await response.json();
        addLog(result.message);
        showBanner(result.message, !result.ok);

        if (result.ok) {
          state.runningKeys.add(tool.key);
          updateToolCard(tool);
        }

        await refreshStatus();
        const settled = result.ok ? await settleRunningState(tool.key) : false;
        if (result.ok && !settled) {
          showBanner(`${tool.label} 启动命令已发送，但未检测到运行进程，请看日志。`, true);
        }
      } catch (error) {
        addLog(`启动失败：${error.message}`);
        showBanner(`启动失败：${error.message}`, true);
      } finally {
        state.startingKeys.delete(tool.key);
        await refreshStatus();
      }
    });

    actions.append(configButton, button);
    card.append(body, configPanel, actions);
    toolGrid.append(card);

    state.toolNodes.set(tool.key, { card, stateText, button, configButton, configPanel, inputs });
    updateToolCard(tool);
  });
}

function updateToolCard(tool) {
  const nodes = state.toolNodes.get(tool.key);
  if (!nodes) {
    return;
  }

  const isRunning = state.runningKeys.has(tool.key);
  const isStarting = !isRunning && state.startingKeys.has(tool.key);
  nodes.card.classList.toggle("running", isRunning);
  nodes.card.classList.toggle("starting", isStarting);

  const stateLabel = isRunning ? "运行中" : isStarting ? "启动中" : "待启动";
  nodes.stateText.className = `tool-state${isRunning ? " running" : ""}${isStarting ? " starting" : ""}`;
  nodes.stateText.innerHTML = `<span class="tool-state-dot"></span><span>${stateLabel}</span>`;

  nodes.button.textContent = isRunning ? "已运行" : isStarting ? "启动中..." : "启动";
  nodes.button.disabled = isRunning || isStarting || state.sequenceRunning;
  nodes.configButton.disabled =
    isRunning || isStarting || state.sequenceRunning || !(Array.isArray(tool.options) && tool.options.length > 0);
}

function createSequenceStepRow(step = {}) {
  const row = document.createElement("div");
  row.className = "sequence-step-row";

  const order = document.createElement("div");
  order.className = "sequence-step-order";

  const toolSelect = document.createElement("select");
  toolSelect.className = "sequence-tool-select";
  state.sequenceTools.forEach((tool) => {
    const option = document.createElement("option");
    option.value = tool.key;
    option.textContent = tool.label;
    toolSelect.append(option);
  });
  const defaultTool = step.tool || state.sequenceTools[0]?.key || "";
  toolSelect.value = defaultTool;

  const minutesInput = document.createElement("input");
  minutesInput.className = "sequence-minutes";
  minutesInput.type = "number";
  minutesInput.min = "1";
  minutesInput.max = "1440";
  minutesInput.step = "1";
  minutesInput.value = step.minutes ?? 60;

  const actions = document.createElement("div");
  actions.className = "sequence-step-actions";

  const upButton = document.createElement("button");
  upButton.type = "button";
  upButton.textContent = "上移";
  upButton.addEventListener("click", () => {
    const previous = row.previousElementSibling;
    if (previous) {
      sequenceStepsContainer.insertBefore(row, previous);
      refreshSequenceOrderLabels();
    }
  });

  const downButton = document.createElement("button");
  downButton.type = "button";
  downButton.textContent = "下移";
  downButton.addEventListener("click", () => {
    const next = row.nextElementSibling;
    if (next) {
      sequenceStepsContainer.insertBefore(next, row);
      refreshSequenceOrderLabels();
    }
  });

  const removeButton = document.createElement("button");
  removeButton.type = "button";
  removeButton.textContent = "删除";
  removeButton.addEventListener("click", () => {
    row.remove();
    refreshSequenceOrderLabels();
  });

  actions.append(upButton, downButton, removeButton);
  row.append(order, toolSelect, minutesInput, actions);
  sequenceStepsContainer.append(row);
  refreshSequenceOrderLabels();
}

function refreshSequenceOrderLabels() {
  const rows = sequenceStepsContainer.querySelectorAll(".sequence-step-row");
  rows.forEach((row, index) => {
    const label = row.querySelector(".sequence-step-order");
    if (label) {
      label.textContent = `第 ${index + 1} 步`;
    }
  });
}

function ensureSequenceHasRows() {
  if (!state.sequenceTools.length) {
    return;
  }
  if (!sequenceStepsContainer.querySelector(".sequence-step-row")) {
    createSequenceStepRow({ tool: "kuaishou", minutes: 60 });
    createSequenceStepRow({ tool: "douyin", minutes: 60 });
  }
}

function syncSequenceRowToolOptions() {
  const rows = sequenceStepsContainer.querySelectorAll(".sequence-step-row");
  rows.forEach((row) => {
    const select = row.querySelector(".sequence-tool-select");
    if (!select) {
      return;
    }
    const currentValue = select.value;
    select.innerHTML = "";
    state.sequenceTools.forEach((tool) => {
      const option = document.createElement("option");
      option.value = tool.key;
      option.textContent = tool.label;
      select.append(option);
    });
    if ([...select.options].some((item) => item.value === currentValue)) {
      select.value = currentValue;
    }
  });
}

function getSequencePayloadSteps() {
  const rows = sequenceStepsContainer.querySelectorAll(".sequence-step-row");
  const steps = [];
  rows.forEach((row) => {
    const tool = row.querySelector(".sequence-tool-select")?.value || "";
    const minutesRaw = row.querySelector(".sequence-minutes")?.value || "";
    const minutes = Number.parseInt(minutesRaw, 10);
    if (tool && Number.isFinite(minutes) && minutes > 0) {
      steps.push({ tool, minutes });
    }
  });
  return steps;
}

function renderSequenceStatus(sequence) {
  const sequenceData = sequence || {};
  state.sequenceRunning = !!sequenceData.running;
  if (!sequenceData.running) {
    sequenceStatus.textContent = `轮播状态：${sequenceData.message || "未启动"}`;
  } else {
    const cycleText = sequenceData.total_cycles
      ? `第 ${sequenceData.current_cycle || 1}/${sequenceData.total_cycles} 轮`
      : "运行中";
    const stepText = sequenceData.current_step_label ? `，当前：${sequenceData.current_step_label}` : "";
    sequenceStatus.textContent = `轮播状态：${cycleText}${stepText}`;
  }

  sequenceStartButton.disabled = state.sequenceRunning;
  sequenceAddStepButton.disabled = state.sequenceRunning;
  sequenceCyclesInput.disabled = state.sequenceRunning;
  sequenceStepStopSelect.disabled = state.sequenceRunning;
  sequenceStopButton.disabled = !state.sequenceRunning;
  state.tools.forEach((tool) => updateToolCard(tool));
}

async function refreshStatus() {
  const response = await fetch("/api/status");
  const data = await response.json();
  renderDevices(data.devices);
  renderRunning(data.running);
  renderTools(data.tools);
  state.sequenceTools = Array.isArray(data.sequence_tools) ? data.sequence_tools : [];
  syncSequenceRowToolOptions();
  ensureSequenceHasRows();
  renderSequenceStatus(data.sequence || {});
}

async function settleRunningState(toolKey) {
  for (let i = 0; i < 10; i += 1) {
    await new Promise((resolve) => setTimeout(resolve, 800));
    const response = await fetch("/api/status");
    const data = await response.json();
    renderDevices(data.devices);
    renderRunning(data.running);
    renderTools(data.tools);
    state.sequenceTools = Array.isArray(data.sequence_tools) ? data.sequence_tools : state.sequenceTools;
    renderSequenceStatus(data.sequence || {});
    if (data.running.some((item) => item.key === toolKey)) {
      return true;
    }
  }
  return false;
}

refreshButton.addEventListener("click", async () => {
  await refreshStatus();
  addLog("状态已刷新。");
  showBanner("状态已刷新。");
});

stopButton.addEventListener("click", async () => {
  stopButton.disabled = true;
  try {
    const selectedStopMode =
      [...stopModeInputs].find((item) => item.checked)?.value || "stay";
    const response = await fetch("/api/stop", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ mode: selectedStopMode }),
    });
    const result = await response.json();
    addLog(result.message);
    showBanner(result.message, !result.ok);
    state.startingKeys.clear();
    await refreshStatus();
  } catch (error) {
    addLog(`停止失败：${error.message}`);
    showBanner(`停止失败：${error.message}`, true);
  } finally {
    stopButton.disabled = false;
  }
});

sequenceAddStepButton.addEventListener("click", () => {
  createSequenceStepRow({ minutes: 60 });
});

sequenceStartButton.addEventListener("click", async () => {
  const steps = getSequencePayloadSteps();
  if (!steps.length) {
    showBanner("请至少配置一个轮播步骤。", true);
    return;
  }

  const cycles = Number.parseInt(sequenceCyclesInput.value, 10);
  if (!Number.isFinite(cycles) || cycles < 1) {
    showBanner("循环次数必须大于 0。", true);
    return;
  }

  sequenceStartButton.disabled = true;
  try {
    const response = await fetch("/api/sequence/start", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({
        steps,
        cycles,
        step_stop_mode: sequenceStepStopSelect.value || "exit",
      }),
    });
    const result = await response.json();
    addLog(result.message);
    showBanner(result.message, !result.ok);
    await refreshStatus();
  } catch (error) {
    addLog(`轮播启动失败：${error.message}`);
    showBanner(`轮播启动失败：${error.message}`, true);
  } finally {
    sequenceStartButton.disabled = false;
  }
});

sequenceStopButton.addEventListener("click", async () => {
  sequenceStopButton.disabled = true;
  try {
    const response = await fetch("/api/sequence/stop", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ mode: sequenceStepStopSelect.value || "exit" }),
    });
    const result = await response.json();
    addLog(result.message);
    showBanner(result.message, !result.ok);
    await refreshStatus();
  } catch (error) {
    addLog(`轮播停止失败：${error.message}`);
    showBanner(`轮播停止失败：${error.message}`, true);
  } finally {
    sequenceStopButton.disabled = false;
  }
});

addLog("控制台已载入。");
showBanner("控制台已就绪，可先设置参数再启动工具。");
refreshStatus().catch((error) => addLog(`初次加载失败：${error.message}`));
setInterval(() => {
  refreshStatus().catch((error) => addLog(`自动刷新失败：${error.message}`));
}, 5000);
