test_biomass_url<- 'https://docs.google.com/spreadsheets/d/1JVTRm1uQCrcOjXCULBYEgbW5oyd1S7SVGq6D1JpwCW4/edit?gid=0#gid=0'

# optional environment variables, e.g. from .Renviron
PROJECT_EMAIL=Sys.getenv("PROJECT_EMAIL")
PROJECT_SHARE_DRIVE=Sys.getenv("PROJECT_SHARE_DRIVE")
PROJECT_SHARE_DRIVE_PATH=Sys.getenv("PROJECT_SHARE_DRIVE_PATH")
TEST_URL=Sys.getenv("TEST_URL")
TEST_ID_LIST_URL=Sys.getenv("TEST_ID_LIST_URL")
TEST_TEMPLATE_URL=Sys.getenv("TEST_TEMPLATE_URL")

library(testthat)
library(googledrive)
library(googlesheets4)

# Tests that read from Google use the cached token from an earlier interactive login.
# Log in once interactively with gdrive_setup(); without a token, Google tests skip.
google_auth_for_testing <- function() {
  suppressWarnings(gdrive_setup())
}

skip_if_no_google <- function() {
  testthat::skip_if_not(google_auth_for_testing(), "no cached Google login; run gdrive_setup() interactively once")
}
