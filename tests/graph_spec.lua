-- The dependency graph and the orphan list the installer draws from the registered plugins.

local loader = require("lvim-pkg.loader")

describe("lvim-pkg: the plugin dependency graph")

local function reg(repo, deps)
    return { repo = repo, dependencies = deps or {} }
end

it("lists what a plugin requires and what requires it, dependencies first in the load order", function()
    loader.register({
        ["app"] = reg("o/app", { "o/ui", "o/base" }),
        ["ui"] = reg("o/ui", { "o/base" }),
        ["base"] = reg("o/base"),
        ["alone"] = reg("o/alone"),
    })
    local g = loader.graph()
    eq({ "base", "ui" }, g.nodes.app.requires)
    eq({ "app", "ui" }, g.nodes.base.required_by)
    eq({}, g.nodes.alone.requires)
    eq({}, g.cycles)
    local at = {}
    for i, n in ipairs(g.order) do
        at[n] = i
    end
    eq(4, #g.order)
    assert(at.base < at.ui and at.ui < at.app, "dependencies load before what needs them")
end)

it("resolves a dependency by repo, by module name, and drops one nobody registered", function()
    loader.register({
        ["picker"] = reg("o/lvim-fuzzy-picker"),
        ["host"] = reg("o/host", { "o/lvim-fuzzy-picker", "o/missing", "picker", "o/host" }),
    })
    local g = loader.graph()
    eq({ "picker" }, g.nodes.host.requires)
    eq({ "host" }, g.nodes.picker.required_by)
end)

it("reports a cycle once, as a path that ends where it began", function()
    loader.register({
        ["a"] = reg("o/a", { "o/b" }),
        ["b"] = reg("o/b", { "o/c" }),
        ["c"] = reg("o/c", { "o/a" }),
    })
    local g = loader.graph()
    eq(1, #g.cycles)
    eq({ "a", "b", "c", "a" }, g.cycles[1])
    eq(3, #g.order, "a cycle still leaves every plugin in the order")
end)

describe("lvim-pkg: orphans")

it("names a checkout on disk that no spec declares, and ignores a ghost lockfile entry", function()
    local dir = vim.fn.tempname()
    vim.fn.mkdir(dir, "p")
    loader.register({ ["kept"] = reg("o/kept") })
    local list = loader.orphans_of({
        { spec = { name = "kept" }, path = dir },
        { spec = { name = "stray" }, path = dir },
        { spec = { name = "ghost" }, path = dir .. "/gone" },
    })
    eq({ { name = "stray", path = dir } }, list)
    loader.register({})
end)
