# Creates data/nhanes_ncd.rda from public-domain U.S. CDC NHANES 2017-2018 files.
# Variables: demographics, survey design (SDMVPSU, SDMVSTRA, WTINT2YR),
# poverty-income ratio (INDFMPIR, top-coded at 5.00), BMI (BMXBMI), and
# self-reported doctor-diagnosed chronic conditions (raw 1/2/3/7/9 codes).
# Source: U.S. Centers for Disease Control and Prevention (CDC), National Center
# for Health Statistics (NCHS), Public Use Data Files (public domain).

if (!requireNamespace("foreign", quietly = TRUE)) {
  stop("Recommended package 'foreign' is required to read CDC XPT files.")
}

base <- "https://wwwn.cdc.gov/Nchs/Data/Nhanes/Public/2017/DataFiles/"
read_cdc <- function(f) {
  tf <- tempfile(fileext = ".xpt")
  utils::download.file(paste0(base, f), tf, mode = "wb", quiet = TRUE)
  foreign::read.xport(tf)
}

demo <- read_cdc("DEMO_J.XPT")
bpq  <- read_cdc("BPQ_J.XPT")
diq  <- read_cdc("DIQ_J.XPT")
mcq  <- read_cdc("MCQ_J.XPT")
bmx  <- read_cdc("BMX_J.XPT")

merged <- Reduce(
  function(a, b) merge(a, b, by = "SEQN", all.x = TRUE),
  list(
    demo[, c("SEQN", "SDMVPSU", "SDMVSTRA", "WTINT2YR", "WTMEC2YR",
             "RIDAGEYR", "RIAGENDR", "RIDRETH3", "INDFMPIR")],
    bpq[, c("SEQN", "BPQ020")],
    diq[, c("SEQN", "DIQ010")],
    mcq[, c("SEQN", "MCQ160A", "MCQ010", "MCQ160C", "MCQ160D", "MCQ160F", "MCQ160O")],
    bmx[, c("SEQN", "BMXBMI")]
  )
)

# Restrict to adults >= 20 years (NHANES medical conditions & blood pressure module)
ad <- merged[merged$RIDAGEYR >= 20, ]
ad <- ad[order(ad$SEQN), ]
rownames(ad) <- NULL

nhanes_ncd <- data.frame(
  seqn       = as.integer(ad$SEQN),
  sdmvpsu    = as.integer(ad$SDMVPSU),
  sdmvstra   = as.integer(ad$SDMVSTRA),
  wtint2yr   = as.numeric(ad$WTINT2YR),
  wtmec2yr   = as.numeric(ad$WTMEC2YR),
  age        = as.integer(ad$RIDAGEYR),
  sex        = factor(ifelse(ad$RIAGENDR == 1, "Male", "Female"),
                      levels = c("Female", "Male")),
  race_eth   = factor(
    ad$RIDRETH3,
    levels = c(1, 2, 3, 4, 6, 7),
    labels = c("Mexican American", "Other Hispanic", "Non-Hispanic White",
               "Non-Hispanic Black", "Non-Hispanic Asian", "Other / Multi-racial")
  ),
  pir        = as.numeric(ad$INDFMPIR),
  bmi        = round(as.numeric(ad$BMXBMI), 1),
  htn_raw    = as.integer(ad$BPQ020),
  dm_raw     = as.integer(ad$DIQ010),
  arth_raw   = as.integer(ad$MCQ160A),
  asthma_raw = as.integer(ad$MCQ010),
  chd_raw    = as.integer(ad$MCQ160C),
  angina_raw = as.integer(ad$MCQ160D),
  stroke_raw = as.integer(ad$MCQ160F),
  copd_raw   = as.integer(ad$MCQ160O),
  stringsAsFactors = FALSE
)

save(nhanes_ncd, file = "data/nhanes_ncd.rda", compress = "xz")
message("Saved data/nhanes_ncd.rda: ", nrow(nhanes_ncd), " rows x ",
        ncol(nhanes_ncd), " cols (",
        round(file.info("data/nhanes_ncd.rda")$size / 1024, 1), " KB)")
