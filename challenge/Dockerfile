# The VERA challenge's image: the engine's base image plus what the targets scripts
# (challenge/targets/) need. Built by .github/workflows/docker.yaml as ci$docker_image.
# Change the engine version here and in the workflows together.
FROM ghcr.io/rqthomas/challenge-ci:v0.2.0-rc.1

# rLakeAnalyzer: thermocline depth and Schmidt stability. pacman: loaded by two of VERA's
# target functions. The rest (tidyverse, googlesheets4, httr, RCurl, curl, glue) are in the base.
RUN install2.r --error rLakeAnalyzer pacman RCurl
