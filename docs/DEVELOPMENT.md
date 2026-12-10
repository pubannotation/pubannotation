# Development guide

[Back to README](../README.md) · [Deployment guide](DEPLOYMENT.md)

Run the commands below from the repository root unless otherwise noted.

## Requirements

Please use it with
* Ruby 4.0.10,
* PostgreSQL 15 or later,
* Elasticsearch 9.x,
* [redis](https://redis.io/)
* [Ollama](https://ollama.com/) (for media caption generation)
* [whisper.cpp](https://github.com/ggml-org/whisper.cpp) (for audio transcription)
* [ffmpeg](https://ffmpeg.org/) (for detecting silent audio and extracting audio from video before transcription)

### Ollama setup (for media caption generation)

Install Ollama:
```
$ brew install ollama
```

Start Ollama:
```
$ ollama serve
```

Pull the moondream model and list it in `OLLAMA_CAPTION_MODELS` (e.g. `OLLAMA_CAPTION_MODELS=moondream`);
docs can't be generated from images unless it lists at least one model:
```
$ ollama pull moondream
```

For medical images, also pull a medically-tuned model and add it to `OLLAMA_CAPTION_MODELS`
(comma-separated; the first is the default):
```
$ ollama pull medgemma:4b
```

### whisper.cpp setup (for audio transcription)

Install whisper.cpp:
```
$ brew install whisper-cpp
```

Download a model (e.g. base.en; the Homebrew formula does not bundle a download script, so fetch the `.bin` file directly):
```
$ mkdir -p ~/models
$ curl -L -o ~/models/ggml-base.en.bin https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-base.en.bin
```

Note: the Homebrew build has no `whisper-server` binary, so transcription runs via `whisper-cli` directly instead of an HTTP server:
```
$ whisper-cli -m ~/models/ggml-base.en.bin -f path/to/audio.wav
```

For local development, set `WHISPER_MODEL_PATH` in the repository's `.env`
file so Rails and Sidekiq can use the downloaded model.

```dotenv
WHISPER_MODEL_PATH=~/models/ggml-base.en.bin
```

### ffmpeg setup (for detecting silent audio and extracting audio from video before transcription)

Install ffmpeg:
```
$ brew install ffmpeg
```

If your system does not already have an installation of ruby, you need to install it. Using [rvm](https://rvm.io/) is generally a recommended way to install ruby in your system.

### Job execution preparation for Mac
#### Redis installation

```
$ brew install redis
```

#### Launch Redis

Start redis-server by specifying the location of `redis.conf`.
```
$ redis-server /usr/local/etc/redis.conf
```


## Development
### Docker Compose

With Docker Engine/Docker Desktop and Docker Compose installed, run:

```sh
docker compose up --build -d
docker compose logs -f setup ollama-setup web worker
```

Open http://localhost:3000. Set `PUBANNOTATION_PORT=3001` before the command if
port 3000 is already in use. The first build downloads Ruby and the gems and can
take several minutes.

The development stack includes Ruby 4.0.10, Rails, a Sidekiq worker, PostgreSQL 17,
Redis 7.4, Elasticsearch 9 (matching the current Elasticsearch client gem), and
Ollama 0.34.2.
Compose waits for the backing services, then prepares the database and search
index before starting web and worker. A fresh database loads `db/seeds.rb`,
including the development account `admin@pubannotation.org` / `abc123`.
This configuration is for local development; only the web port is published,
on localhost.

Source files are mounted from the checkout. Rebuild after changing the Gemfile
or Dockerfile. Database, Redis, search, Ollama models, uploaded files, logs, and temporary files
use Docker volumes, separate from the host's local development data.

```sh
docker compose exec web bin/rails console
docker compose logs --tail=100 worker
docker compose down
```

`docker compose down` keeps the data. `docker compose down --volumes` deletes all
data belonging to this Compose stack. To rerun database preparation after adding
migrations, run `docker compose run --rm setup`.

Rails reads an optional `.env` in the mounted checkout for OAuth and reCAPTCHA
credentials (see `.env.example`). Database, Redis, and Elasticsearch connections
are set by Compose. No image-processing gems are added; the existing Active
Storage image-variant warning may still appear.

Ollama runs on CPU by default, without requiring a host installation or GPU.
On first startup, `ollama-setup` downloads every image-captioning model in
`OLLAMA_CAPTION_MODELS` (the ones users can choose on the doc generation
page, the first being the default; `moondream` unless set in `.env`); web and worker
wait until the downloads succeed. This requires additional disk space and download time (`medgemma:4b`, for
instance, is several GB). The models are kept in the `ollama_data` volume and reused
on subsequent starts. Rails and worker connect to `ollama:11434` internally; the
Ollama port is not published on the host.

Set `OLLAMA_CAPTION_MODELS` in `.env` to use other vision-capable models,
then run `docker compose up -d` to download any missing ones and update web and worker
together. To inspect the installed models or explicitly update one:

```sh
docker compose exec ollama ollama list
docker compose exec ollama ollama pull moondream
```

Compose builds whisper.cpp and downloads the multilingual `base` model to the
`whisper_models` volume before starting the worker. The first download requires
network access and additional disk space. To use another multilingual model,
set `WHISPER_MODEL` in `.env` to `small`, `medium`, `large-v3`, or
`large-v3-turbo`, then run `docker compose up -d`; larger models require more
disk space and memory. Models are retained in the volume, including across
`docker compose down`. The download must succeed before the worker can start.
Check it with `docker compose logs whisper-setup` and verify the CLI with
`docker compose exec worker whisper-cli --help`.

The embedding service and Stardog are not included. Features
using those external services require additional configuration. Inside a
container, `localhost` refers to that container, not the host machine.

### Local Setup and Start

Start PostgreSQL, Redis, and Elasticsearch locally, then run:

```sh
git clone https://github.com/pubannotation/pubannotation.git
cd pubannotation
bin/setup
ruby bin/docker-setup
bin/rails elasticsearch:status
```

`bin/setup` installs dependencies, prepares the database, and clears logs and temporary files.
`ruby bin/docker-setup` runs the same setup script Compose uses, directly against
your local services. It creates the first search index and sets the
`pubannotation_docs` alias when no index is active, then schedules any queued
indexing work. On a fresh installation, the status output should show
`Current Index: pubannotation_docs_v1 (version 1)`.

Start Rails and Sidekiq in separate terminals:

```
bin/rails server
```

```
bundle exec sidekiq -C config/sidekiq.yml
```

### Test
This project uses RSpec for testing. To run the tests, execute:
```
bundle exec rspec
```

### Start sidekiq worker only

Start the worker by specifying the location of sidekiq.yml.

By starting a worker by specifying a queue, only Jobs that belong to that queue can be executed.
```
# Start sidekiq
$ bundle exec sidekiq -C config/sidekiq.yml

# Start by specifying a queue
$ bundle exec sidekiq -C config/sidekiq.yml -q general
```
