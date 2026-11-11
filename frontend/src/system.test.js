import { describe, it, expect, vi } from "vitest"
import { system, dispatchPatch, init } from "./system.js"

describe("dispatchPatch", () => {
  it("dispatches interfacets:api:patch event with defaults", () => {
    system.ruby = { call: vi.fn() }

    dispatchPatch({
      payload: {
        facet: "Hub::Page",
        action: "patch",
        attributes: { status: "done" },
      },
    })

    expect(system.ruby.call).toHaveBeenCalledWith({
      receiver: "Interfacets::Client.system",
      method: "handle",
      args: [{
        destination: { bus: "default", channel: "interfacets:api" },
        type: "interfacets:channel:event",
        payload: {
          type: "interfacets:api:patch",
          facet: "Hub::Page",
          action: "patch",
          attributes: { status: "done" },
        },
      }],
    })
  })

  it("respects custom busId and channelId", () => {
    system.ruby = { call: vi.fn() }

    dispatchPatch({
      busId: "custom_bus",
      channelId: "custom_channel",
      payload: {
        action: "patch",
      },
    })

    expect(system.ruby.call).toHaveBeenCalledWith({
      receiver: "Interfacets::Client.system",
      method: "handle",
      args: [{
        destination: { bus: "custom_bus", channel: "custom_channel" },
        type: "interfacets:channel:event",
        payload: {
          type: "interfacets:api:patch",
          action: "patch",
        },
      }],
    })
  })
})

describe("init & logLevel sanitization", () => {
  const createMockWorker = () => {
    const worker = {
      postMessage: vi.fn((msg) => {
        if (msg.type === "interfacets:start") {
          setTimeout(() => {
            worker.onmessage({ data: { type: "interfacets:started" } })
          }, 0)
        }
      }),
      onmessage: null,
    }
    return worker
  }

  const mockClientSystemJson = {
    assets: {
      const_map: {
        "Interfacets::Client::Assets": ["assets.rb"],
      },
      fs_map: {
        "assets.rb": "# assets code",
      },
    },
  }

  it("sanitizes valid logLevel strings into ruby eval", async () => {
    const worker = createMockWorker()

    await init({
      rubyWorker: worker,
      clientSystemJson: mockClientSystemJson,
      force: true,
      logLevel: "INFO",
    })

    const evalCall = worker.postMessage.mock.calls.find(
      ([msg]) => msg.type === "interfacets:eval" && msg.string.includes("DEFAULT_LOG_LEVEL")
    )

    expect(evalCall).toBeDefined()
    expect(evalCall[0].string).toBe('ENV = {\'DEFAULT_LOG_LEVEL\' => "info" }')
  })

  it("falls back to 'debug' and prevents ruby code injection for malicious logLevel", async () => {
    const worker = createMockWorker()

    await init({
      rubyWorker: worker,
      clientSystemJson: mockClientSystemJson,
      force: true,
      logLevel: 'info"}; system("rm -rf /"); #',
    })

    const evalCall = worker.postMessage.mock.calls.find(
      ([msg]) => msg.type === "interfacets:eval" && msg.string.includes("DEFAULT_LOG_LEVEL")
    )

    expect(evalCall).toBeDefined()
    expect(evalCall[0].string).toBe('ENV = {\'DEFAULT_LOG_LEVEL\' => "debug" }')
  })
})
