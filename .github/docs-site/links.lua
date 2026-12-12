local repo = "https://github.com/saiful-izam/devops-bootcamp-project-v2"

function Link(link)
  local path, suffix = link.target:match("^([^#?]+)(.*)$")
  if not path or path:match("^/") or path:match("^[%w+%.%-]+:") then
    return link
  end

  if path == "README.md" then
    link.target = "/" .. suffix
  elseif path == "architecture.md" then
    link.target = "/architecture" .. suffix
  elseif path:sub(-1) == "/" then
    link.target = repo .. "/tree/main/" .. path .. suffix
  else
    link.target = repo .. "/blob/main/" .. path .. suffix
  end
  return link
end
