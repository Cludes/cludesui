-- Clickable links: the sentence's punctuation and brackets stay out of the
-- copied address; brackets that belong to the address stay in.
local Inner = { GetFont = function() return "x" end }
assert(loadfile("CludesUIChat/CUI_Chat_Links.lua"))("CludesUIChat", { _internals = Inner, ECHAT = {} })
for _, text in ipairs({
    "join https://discord.gg/abc123.",
    "see https://a.com/page, then go",
    "(https://www.wowhead.com/item=19019)",
    "guide <www.example.com/fury>",
    "read www.example.com!",
    "https://en.wikipedia.org/wiki/Mage_(class)",
    "what is https://a.com/x?y=1?",
    "plain https://a.com/x/ end",
}) do
    local urls = {}
    for url in Inner.WrapURLs(text):gmatch("url:(.-)|h%[") do urls[#urls + 1] = url end
    OUT:write(("== %s -> %s\n"):format(text, table.concat(urls, " + ")))
end
