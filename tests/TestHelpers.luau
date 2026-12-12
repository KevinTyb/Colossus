local TestHelpers = {}

local passed = 0
local failed = 0

--Runs one test. Failure is printed and counted then the next runs

function TestHelpers.test(name: string, callback: () -> ())
    local ok, message = pcall(function()
        callback()
    end)

    if ok then
        passed += 1
        print(`[PASS] {name}`)
    else
        failed += 1
        print(`[FAIL] {name}\n       {message}`)
    end
end

function TestHelpers.assertEqual<T>(actual: T, expected: T, message: string?)
    if actual ~= expected then
        error(`{message or "Values differ"}: expected {tostring(expected)}, got {tostring(actual)}`, 2)
    end
end

function TestHelpers.assertErrors(callback: () -> (), message: string?)
    local ok = pcall(callback)
    if ok then
        error(message or "Expected an error, but none was raised", 2)
    end
end

function TestHelpers.finish(suiteName: string)
    print("")
    if failed > 0 then
        error(`{suiteName}: {failed} failed, {passed} passed`, 0)
    end
    print(`{suiteName}: all {passed} tests passed`)
end

return table.freeze(TestHelpers)
