#!/usr/bin/env bash
set -euo pipefail
PROJECT_DIR="$(cd "$(dirname "$0")" && pwd)"
CAPTURE_URL="${CAPTURE_URL:?Set CAPTURE_URL to the exact preview URL}"
CAPTURE_DIR="${CAPTURE_DIR:?Set CAPTURE_DIR outside the source tree}"
RUNTIME_DIR="${RUNTIME_DIR:-/home/runner/work/_temp/omgithub-runtime}"
PLAYWRIGHT_ROOT="${HOME}/.local/share/omgithub-playwright"

/usr/bin/time -p mkdir -p "$CAPTURE_DIR"
/usr/bin/time -p node --input-type=module -e '
import {createRequire} from "node:module";
import {mkdirSync,readFileSync} from "node:fs";
import path from "node:path";
const url=process.env.CAPTURE_URL,output=process.env.CAPTURE_DIR;
const runtime=path.join(process.env.HOME,".local/share/omgithub-playwright");
const require=createRequire(path.join(runtime,"package.json"));
const {chromium}=require("playwright");
const config=JSON.parse(readFileSync(path.join(runtime,process.platform==="darwin"?"metal.json":"linux.json"),"utf8"));
if(process.platform==="linux") process.env.DISPLAY ||= ":"+readFileSync(path.join(runtime,"display"),"utf8").trim();
mkdirSync(output,{recursive:true});
let browser;
const fail=(message,code=1)=>{const error=new Error(message);error.exitCode=code;throw error};
try{
  try{browser=await chromium.launch({...config.browser.launchOptions,timeout:30000})}catch(error){fail(`Browser launch failed: ${error.message}`,75)}
  for(const [name,width,height,isMobile] of [["desktop",1440,900,false],["mobile",390,844,true]]){
    let context,page;
    try{
      context=await browser.newContext({viewport:{width,height},deviceScaleFactor:isMobile?1:1,isMobile,hasTouch:isMobile});
      page=await context.newPage();page.setDefaultTimeout(30000);
      const pageErrors=[];page.on("pageerror",error=>pageErrors.push(error.message));
      let response;
      try{response=await page.goto(url,{waitUntil:"load",timeout:45000})}catch(error){fail(`Navigation failed for ${url}: ${error.message}`,75)}
      if(!response?.ok()) fail(`Preview returned HTTP ${response?.status()??"no response"}`,!response||[408,429,500,502,503,504].includes(response.status())?75:1);
      await page.locator("body").waitFor({state:"visible"});
      await page.waitForFunction(()=>document.readyState==="complete"&&document.querySelector("canvas")?.width>0&&document.querySelector("canvas")?.height>0,{timeout:30000}).catch(error=>fail(`Rendered canvas unavailable: ${error.message}`,1));
      await page.waitForTimeout(1200);
      const rendered=await page.evaluate(()=>{const canvas=document.querySelector("canvas");if(!canvas)return false;const c=document.createElement("canvas");c.width=8;c.height=8;const x=c.getContext("2d");x.drawImage(canvas,0,0,8,8);return [...x.getImageData(0,0,8,8).data].some((v,i)=>i%4!==3&&v>8)});
      if(!rendered) fail("Game canvas is blank after render wait",1);
      if(pageErrors.length) fail(`Page JavaScript error: ${pageErrors.join("; ")}`,1);
      await page.screenshot({path:path.join(output,`final-${name}.png`),timeout:30000});
      console.log(`Captured ${name}: ${width}x${height} at ${url}`);
    }catch(error){throw error}
    finally{await context?.close().catch(()=>{})}
  }
}catch(error){console.error(error);process.exitCode=error.exitCode||1}
finally{await browser?.close().catch(error=>{console.error(error);process.exitCode||=75})}
' 
