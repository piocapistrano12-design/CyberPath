// The only bridge between the page and Electron: a small fixed set of messages.
const { contextBridge, ipcRenderer } = require("electron");
contextBridge.exposeInMainWorld("api", {
  isWindows: process.platform === "win32",
  send: (channel, data) => {
    if (["state", "lock-config", "lock-start", "lock-stop", "arm", "disarm", "attention", "open", "login-item"].includes(channel)) ipcRenderer.send(channel, data);
  },
  lockedToday: () => ipcRenderer.invoke("locked-today"),
  on: (channel, fn) => {
    if (["toggle", "blocked", "lock-event", "lock-problem"].includes(channel)) ipcRenderer.on(channel, (_e, data) => fn(data));
  },
});
