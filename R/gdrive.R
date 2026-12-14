# gdrive.R
#
# Functions to read Google Sheets and Drive files from R using the googlesheets4 and
# googledrive packages with their built-in OAuth client: the first time you connect,
# a browser opens and you log in to Google; the token is cached for later sessions.
# No API key, client ID or credentials file is needed.
#
# Not needed when files are available through Google Drive Desktop (mounted drive).
#
# Author: Pat Bills, ICER and IBEEM, Michigan State University, Spring 2024
# collaborators : see DESCRIPTION of this package

# read-only access to Drive; this scope also lets googlesheets4 read sheet data
gdrive_scopes <- "https://www.googleapis.com/auth/drive.readonly"


#' get the Google account email to use for log-in
#'
#' Optional: if no email is given or set in the environment variable `PROJECT_EMAIL`,
#' gargle uses a cached token if there is only one, otherwise asks in the browser/console.
#'
#' @param drive_email optional character email address
#' @return the email to use, or gargle's default (`NA` unless set by option) if none is available
#' @export
get_drive_email <- function(drive_email = NULL) {
  if (is.null(drive_email) || !nzchar(drive_email)) {
    drive_email <- Sys.getenv("PROJECT_EMAIL")
  }
  if (!nzchar(drive_email)) {
    return(gargle::gargle_oauth_email())
  }
  drive_email
}


#' log in to Google for reading Drive files and Google Sheets
#'
#' Authenticates googledrive and googlesheets4 with one read-only token, using the
#' browser-based OAuth flow of those packages.  Does nothing if both already have a token.
#' Called by the other functions here, but can be run on its own to log in up front.
#'
#' @param drive_email optional email of the Google account.  Defaults to the
#'   environment variable `PROJECT_EMAIL` if set, see [get_drive_email()]
#' @param reset logical, forget the current session's tokens and log in again
#' @returns TRUE if both packages have a token afterwards, otherwise FALSE with a warning
#' @export
gdrive_setup <- function(drive_email = NULL, reset = FALSE) {
  if (reset) {
    googledrive::drive_deauth()
    googlesheets4::gs4_deauth()
  }

  tryCatch({
    if (!googledrive::drive_has_token()) {
      googledrive::drive_auth(email = get_drive_email(drive_email), scopes = gdrive_scopes)
    }
    if (!googlesheets4::gs4_has_token()) {
      googlesheets4::gs4_auth(token = googledrive::drive_token())
    }
  }, error = function(e) {
    warning("could not log in to Google: ", conditionMessage(e), call. = FALSE)
  })

  has_tokens <- googledrive::drive_has_token() && googlesheets4::gs4_has_token()
  if (!has_tokens) {
    warning("no Google token.  Run gdrive_setup() in an interactive session to log in.", call. = FALSE)
  }
  has_tokens
}


#' get a google drive file object from a URL or a file name on a shared drive
#'
#' Looks up a file on Google Drive.  If several files have the same name,
#' all are returned, so check the number of rows in the result.
#' If you don't have permission to access the file or shared drive it will not work.
#'
#' @param file_name_or_url google drive URL, or file name (e.g. myfile.csv) with optional sub-folders (myfiles/myfile.csv)
#' @param shared_drive optional name of the shared drive to look in, defaults to environment variable `PROJECT_SHARE_DRIVE`; ignored for URLs
#' @param drive_path optional common project folder, defaults to environment variable `PROJECT_SHARE_DRIVE_PATH`; ignored for URLs
#' @param drive_email optional email for log-in, see [gdrive_setup()]
#'
#' @return a dribble (googledrive file table), or NULL if log-in failed
get_gsfile <- function(file_name_or_url, shared_drive = NULL, drive_path = NULL, drive_email = NULL) {
  if (!gdrive_setup(drive_email = drive_email)) {
    return(NULL)
  }

  if (grepl("^https", file_name_or_url)) {
    return(googledrive::drive_get(googledrive::as_id(file_name_or_url)))
  }

  shared_drive <- if (!is.null(shared_drive)) shared_drive else Sys.getenv("PROJECT_SHARE_DRIVE")
  drive_path <- if (!is.null(drive_path)) drive_path else Sys.getenv("PROJECT_SHARE_DRIVE_PATH")

  full_file_path <- if (nzchar(drive_path)) paste(drive_path, file_name_or_url, sep = "/") else file_name_or_url
  googledrive::drive_get(path = full_file_path, shared_drive = if (nzchar(shared_drive)) shared_drive else NULL)
}


#' read data in a google sheet from a URL and tab
#'
#' Only for google sheets, not CSVs or other data files.  This is a generic function
#' that does not use a specification file, see [read_data_sheet()] for that.
#'
#' @param gurl url or id of a google sheet
#' @param sheet_id optional the name or number of the tab (1, 2), defaults to 1, see `sheet` in googlesheets4::read_sheet()
#' @param has_description_line does the sheet have row 2 as description of the data, if TRUE (default), remove it
#' @param drive_email optional email for log-in, see [gdrive_setup()]
#' @returns data frame with contents of the tab, or NULL if log-in failed
#' @export
read_gsheet_by_url <- function(gurl, sheet_id = 1, has_description_line = TRUE, drive_email = NULL) {
  if (!gdrive_setup(drive_email)) {
    return(NULL)
  }

  if (!has_description_line) {
    return(googlesheets4::read_sheet(gurl, sheet = sheet_id))
  }

  # column names come from row 1 so columns can be re-ordered; skipping the description
  # row lets googlesheets4 guess column types from the data alone
  col_names <- names(googlesheets4::read_sheet(gurl, sheet = sheet_id, n_max = 0))
  df <- googlesheets4::read_sheet(gurl, sheet = sheet_id, col_names = FALSE, skip = 2)
  names(df) <- col_names
  df
}


#' read in a google sheet formatted for a specific project, validated against a specification
#'
#' Similar to how readr::read_csv works with a spec.
#'  - skips non-data rows at the top that are descriptive
#'  - numeric columns can contain "NA" strings, which become NA
#'  - requires a spec sheet that uses names per `type_converter_fun()`
#'
#' @param gurl google sheet url or ID per googlesheets4
#' @param tab_name sheet tab name or number, passed to the `sheet` param of googlesheets4::read_sheet
#' @param spec.df data.frame that is the specification, must have columns col_name and data_str
#' @param rows_to_skip integer default 1, number of rows to skip after the column names.
#'        some sheets have documentation in the first rows. Use 0 to not skip any rows
#' @param use_readr logical default TRUE, use readr::type_convert() to convert types
#' @param quiet logical default TRUE, suppress googlesheets4 messages about the sheet and range
#' @returns data.frame (or list of data.frame and `warnings` if there were conversion problems), or NA if the columns don't match the spec
#' @export
read_data_sheet <- function(gurl, tab_name, spec.df, rows_to_skip = 1, use_readr = TRUE, quiet = TRUE) {
  if (!gdrive_setup()) {
    return(NA)
  }

  if (quiet) googlesheets4::local_gs4_quiet()

  file_name <- googlesheets4::gs4_get(gurl)$name

  # read everything as character so the spec drives the type conversion
  df <- googlesheets4::read_sheet(gurl, sheet = tab_name, col_types = "c", na = c("", "NA"))

  if (rows_to_skip > 0) {
    df <- df[-seq_len(rows_to_skip), ]
  }

  # do not allow deviations from the spec's column names
  erroneous_col_names <- setdiff(names(df), spec.df$col_name)
  missing_col_names <- setdiff(spec.df$col_name, names(df))

  if (length(missing_col_names) > 0 || length(erroneous_col_names) > 0) {
    if (length(erroneous_col_names) > 0) {
      warning(file_name, " ", tab_name, " has erroneous column names: ", paste(erroneous_col_names, collapse = ", "))
    }
    if (length(missing_col_names) > 0) {
      warning(file_name, " ", tab_name, " has missing columns: ", paste(missing_col_names, collapse = ", "))
    }
    return(NA)
  }

  if (use_readr) {
    df <- readr::type_convert(df,
                              col_types = spec_to_readr_col_types(spec.df),
                              na = c("", "NA"))

    readr_problems <- readr::problems(df)
    if (nrow(readr_problems) > 0 && !"warnings" %in% names(df)) {
      df <- list(df, warnings = readr_problems)
    }
  } else {
    for (col_name in names(df)) {
      col_type <- spec.df[spec.df$col_name == col_name, ]$data_str
      if (length(col_type) == 0) {
        warning("column not found in specification ", col_name, " ... not converting")
      } else {
        convert_function <- type_converter_fun(col_type)
        df[[col_name]] <- convert_function(df[[col_name]])
      }
    }
  }

  df
}


#' get the modified time stamp of a google drive file
#'
#' @param gfile a file object (dribble) from google drive, see `get_gsfile()`
#' @return timestamp value
#' @export
gfile_modified_time <- function(gfile) {
  gfile$drive_resource[[1]]$modifiedTime
}


#' remove line(s) from a text file, used to drop the column description line in data-entry CSVs
#'
#' Reads the whole file, so can be slow for large files.  Writes POSIX line endings.
#'
#' @param local_file_path path to text file on your disk, relative or absolute
#' @param line_numbers default 2, a number or vector of line numbers to remove (2:5)
#' @param new_file_path optional path to write to, by default overwrites `local_file_path`
#' @return path of the file written
remove_comment_line <- function(local_file_path, line_numbers = 2, new_file_path = NULL) {
  new_file_path <- if (!is.null(new_file_path)) new_file_path else local_file_path
  filelines <- readr::read_lines(local_file_path)
  filelines <- filelines[-line_numbers]
  readr::write_lines(filelines, file = new_file_path)
  new_file_path
}


#' download a CSV file or google sheet from google drive and read into memory
#'
#' A google sheet is exported as CSV, which includes only the first tab; use
#' [read_gsheet_by_url()] for other tabs.  If several files are found with the
#' same name, warns and reads only the first, which may not be the most recent.
#'
#' @param file_name_or_url file name (e.g. myfile.csv) with optional path, or google drive URL
#' @param shared_drive optional shared drive name, see [get_gsfile()]
#' @param drive_path optional common project folder, see [get_gsfile()]
#' @param has_comment_line TRUE (default) if line 2 holds comments/directions that should be removed
#' @returns a tibble, or NULL if log-in failed
#' @export
read_gcsv <- function(file_name_or_url, shared_drive = NULL, drive_path = NULL, has_comment_line = TRUE) {
  gs_file <- get_gsfile(file_name_or_url, shared_drive, drive_path)
  if (is.null(gs_file)) {
    return(NULL)
  }

  if (nrow(gs_file) == 0) {
    stop("no file found on google drive: ", file_name_or_url)
  }
  if (nrow(gs_file) > 1) {
    warning("multiple files discovered, selecting the first one")
  }

  local_file <- file.path(tempdir(), gs_file[1, ]$name)
  local_file_infos <- googledrive::drive_download(gs_file[1, ], path = local_file, type = "csv", overwrite = TRUE)

  local_file_path <- local_file_infos$local_path
  if (has_comment_line) {
    local_file_path <- remove_comment_line(local_file_path, line_numbers = 2)
  }

  readr::read_csv(file = local_file_path)
}
