#!/usr/bin/env bash
set -euo pipefail
PROJECT_DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$PROJECT_DIR"
PORT="${PORT:-3000}"
DIST_DIR="$PROJECT_DIR/dist"
METADATA_DIR="${OPENCODE_WEB_DIR:-${RUNNER_TEMP:-/tmp}/omgithub-web}"
DEPLOYMENT_FILE="$METADATA_DIR/deployment-output.json"

/usr/bin/time -p mkdir -p "$PROJECT_DIR" "$METADATA_DIR"
# This project has no third-party dependencies or package manifest; its build is a static copy.
/usr/bin/time -p rm -rf "$DIST_DIR"
/usr/bin/time -p mkdir -p "$DIST_DIR"
/usr/bin/time -p cp -R "$PROJECT_DIR/public/." "$DIST_DIR/"
/usr/bin/time -p node -e 'const fs=require("fs");const out={project:process.argv[1],directory:process.argv[2]};fs.writeFileSync(process.argv[3],JSON.stringify(out)+"\n")' "$PROJECT_DIR" "$DIST_DIR" "$DEPLOYMENT_FILE"
echo "Serving $DIST_DIR on port $PORT"
/usr/bin/time -p node -e '
const http=require("http"),fs=require("fs"),path=require("path");
const root=path.resolve(process.argv[1]),port=Number(process.env.PORT||3000);
const types={".html":"text/html; charset=utf-8",".css":"text/css; charset=utf-8",".js":"text/javascript; charset=utf-8",".json":"application/json",".png":"image/png",".jpg":"image/jpeg",".svg":"image/svg+xml"};
http.createServer((req,res)=>{
  let pathname;try{pathname=decodeURIComponent(new URL(req.url,"http://localhost").pathname)}catch{res.writeHead(400).end("Bad request");return}
  let file=path.resolve(root,"."+pathname);if(!file.startsWith(root+path.sep)&&file!==root){res.writeHead(403).end("Forbidden");return}
  try{if(fs.statSync(file).isDirectory())file=path.join(file,"index.html")}catch{}
  if(!fs.existsSync(file)||!fs.statSync(file).isFile())file=path.join(root,"index.html");
  res.setHeader("Content-Type",types[path.extname(file)]||"application/octet-stream");res.setHeader("Cache-Control","no-store");fs.createReadStream(file).on("error",()=>{res.writeHead(500).end("Read error")}).pipe(res);
}).listen(port,"0.0.0.0",()=>console.log(`Static server ready at http://0.0.0.0:${port}`));
' "$DIST_DIR"
