# sandbox
Just a general repo to try out different things
# Homelab
This is a script I created while setting up my homelab, hosted on a raspberry pi with an external hard drive for media. I use docker containers to run most services. For my use case, I have pi-hole, portainer for management, audiobookshelf for a UI to download audiobooks (maybe I'll expand it to podcasts later, but not yet), a calibre-web instance to serve my ebook library, a node with tiddlywiki instance to serve multiple wikis, samba file shares. This is designed to be an idempotent script, with confirmation of each step.