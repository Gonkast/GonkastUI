local _, ns = ...

ns.Private = nil

getmetatable(ns).__metatable = false
