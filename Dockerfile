FROM node:24-bookworm-slim

# System Chromium brings its own shared libs; the app uses it via CHROMIUM_PATH
RUN apt-get update \
  && apt-get install -y --no-install-recommends chromium fonts-liberation fonts-noto-color-emoji \
  && rm -rf /var/lib/apt/lists/*

# Linux has no Georgia, so pages fall back to narrower Liberation Serif and look zoomed out.
# Gelasio is metric-compatible with Georgia and covers the rupee sign (U+20B9). Alias the
# family so Chromium picks it when a page asks for Georgia.
RUN mkdir -p /usr/share/fonts/truetype/gelasio \
  && node -e "const fs=require('fs');const base='https://raw.githubusercontent.com/google/fonts/90eb9d28b0fe86d0488a49b25cb219caea7f5222/ofl/gelasio/';Promise.all([['Gelasio%5Bwght%5D.ttf','Gelasio.ttf'],['OFL.txt','OFL.txt']].map(async([src,dst])=>{const r=await fetch(base+src);if(!r.ok)throw new Error(r.status+' '+src);fs.writeFileSync('/usr/share/fonts/truetype/gelasio/'+dst,Buffer.from(await r.arrayBuffer()));})).catch(e=>{console.error(e);process.exit(1)})" \
  && printf '%s\n' \
    '<?xml version="1.0"?>' \
    '<!DOCTYPE fontconfig SYSTEM "fonts.dtd">' \
    '<fontconfig>' \
    '  <alias binding="same">' \
    '    <family>Georgia</family>' \
    '    <prefer><family>Gelasio</family></prefer>' \
    '  </alias>' \
    '</fontconfig>' > /etc/fonts/local.conf \
  && fc-cache -f

ENV PUPPETEER_SKIP_DOWNLOAD=true \
    CHROMIUM_PATH=/usr/bin/chromium

WORKDIR /app

# Dev deps are needed for the checks and the client build, then pruned
COPY package.json package-lock.json ./
RUN npm ci

COPY . .

# A type error or failing test stops the image from building
RUN npm run typecheck && npm test && npm run build:client && npm prune --omit=dev

ENV NODE_ENV=production
ENV HOST=0.0.0.0

# Chromium runs with --no-sandbox, so keep it off root
USER node

EXPOSE 3000
# Node 22.18+ runs .ts directly by stripping the types
CMD ["node", "src/index.ts"]
