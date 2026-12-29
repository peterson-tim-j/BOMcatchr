#' Source data URLs and attributes.
#'
#' @description
#' \code{extract_infill_options} gets options for identifying data anomalies and infilling data gaps.
#'
#' @details
#' \code{extract_data} identifies data anomalies and infills gaps in the extracted
#' \code{vars} data using a named list of options. This function returns the default
#' options for this error handling.
#'
#' The returned list contains the named items below. When applied, the gaps and
#' anomalies are handled as describe below and in the listed order. The infilling
#' formula below are derived from published meteorological relationships, though
#' simplified to a linear form where required to allow efficient and reproducible
#' fitting. No formula was found for rainfall. The formula use standard R formula
#' syntax and allow for interaction effects. Here the interaction effects are used
#' for the infilling of tmin and tmax, whereby the fitted slope and intercept
#' are adjusted for each month. The available interaction terms include all
#' extracted variables plus the discrete values of \code{months} and \code{quarters}.
#' Finally, any gaps that remain after the formula infilling are infilled by the
#' generic method defined by \code{other}.
#' \itemize{
#'  \item{\code{anomalies}: Named list defining the plausible values for
#'  each variable.}
#'  \item{\code{tmin}: The regression formula for infilling gaps in tmin. The default is
#'  \code{'tmin ~ tmax * factor(months)'}. Importantly, the default fits different
#'  regression coefficients for each month. This should produce
#'  a tmin less than or equal to tmax, but it is not guaranteed.}
#'  \item{\code{tmax}: The regression formula for infilling gaps in tmax. The default is
#'  \code{'tmax ~ tmin * factor(month)'}. Again, the coefficients are fit by month
#'  and it is not guaranteed that tmax is greater then or equal to tmin.}
#'  \item{\code{vprp_9am}: The regression formula for backcasting 9am vapour pressure
#'  estimates prior to the first observation (1/1/1970). The default is \code{'log(vprp) ~ tmin + 0'}.
#'  The default formula is from Wang et al. (2004). Here, Wang et al. (2004) eq. 4 is
#'  simplified to a linear equation, the parameter coefficients from eq. 4 are replaced
#'  with regression estimates and tmin is here deemed an adequate estimate for the
#'  dew point temperature. Given that the regression parameters are estimated at
#'  each grid cell using the observed vapour pressure data, these impact of these
#'  simplifications is likely to be minimal. In applying this infilling step, each
#'  vapour pressure variable (9am and 3pm) are infilled.}
#'  \item{\code{vprp_3pm}: as per \code{vprp_9am}}.
#'  \item{\code{solarrad}: The regression formula for backcasting solar radiation
#'  estimates prior to the first observation (1/1/1990) and infilling gaps after
#'  the first observation. The default is \code{'solarrad ~ tmin + tmax + 0'}. The
#'  default formula is from Liu et al. (2001). It uses daily uses daily temperature
#'  data and forces a zero intercept. Regression parameters are then estimated using
#'  the observed record at each grid cell. Note, Liu et al. (2001) do report on
#'  more accurate predictors of solar radiation. However, these options require
#'  fitting of a nonlinear equation at each grid cell. To ensure efficient and
#'  reproducible estimates, here the formula is restricted to linear forms. Additionally,
#'  the extracted data with solar radiation data should span many years to ensure
#'  sufficient data for the regression.
#'  }
#'  \item{\code{other}: A character string defining how remaining gaps should be
#'  handled. The options are \code{'DoY average'}, \code{'monthly average'} and
#'  \code{'seasonal average'}. Note, \code{'DoY average'} use the extracted
#'  observed data to calculate the mean for each calender day. If, say, there are
#'  ten years of daily data, then each day of the year will have ten observations.
#'  All gaps of the same corresponding calender day will then be assigned the mean.
#'  The same approach is used for \code{'monthly average'}, \code{'seasonal average'}.}
#' }
#' The criteria to identify plausible data are:
#' \itemize{
#'    \item{tmin <= tmax}
#'    \item{-50 <= tmin <= -50 degree Celcius}
#'    \item{-50 <= tmax <= 50 degree Celcius}
#'    \item{precip >= 0 mm/day}
#'    \item{precip.monthly >= 0 mm/month}
#'    \item{precip.RMSE >= 0 mm/day}
#'    \item{0 <= vprp_9am <= 125 hpa}
#'    \item{0 <= vprp_3pm <= 125 hpa}
#'    \item{0 <= solarrad <= 50 MJ/m^2/day}
#'  }
#'
#' @return
#' Named list of the following items:
#' \itemize{
#'  \item{\code{anomalies}: named list of rules for anomalies. Each item is the name of a variable and
#'  its contents is the rule for an anomaly.}
#'  \item{\code{tmin}: formula for infilling tmin data gaps.}
#'  \item{\code{tmax}: formula for infilling tmax data gaps.}
#'  \item{\code{vprp_9am}: formula for infilling vprp_9am data gaps.}
#'  \item{\code{vprp_3pm}: formula for infilling vprp_3pm data gaps.}
#'  \item{\code{solarrad}: formula for infilling solarrad data gaps.}
#'  \item{\code{other}: character string defining the infilling function for remaining gaps.}
#' }
#'
#' @examples
#' opt = extract_infill_options()
#'
#' @export
extract_infill_options <- function() {

  opt = list()

  opt$anomalies = list()
  opt$anomalies$tmin <- c('<=60', '>= -50', '<= tmax')
  opt$anomalies$tmax <- c('<=60', '>= -50', '>= tmin')
  opt$anomalies$precip <- c('>=0')
  opt$anomalies$precip.monthly <- c('>=0')
  opt$anomalies$precip.RMSE <- c('>=0')
  opt$anomalies$vprp_9am <- c('>=0', '<= 125')
  opt$anomalies$vprp_3pm <- c('>=0', '<= 125')
  opt$anomalies$solarrad <- c('>=0', '<= 50')

  # Infilling formula
  opt$tmin <- as.formula('tmin ~ tmax * months')
  opt$tmax <- as.formula('tmax ~ tmin * months')
  opt$vprp_9am <- as.formula('log(vprp_9am) ~ tmin + 0')
  opt$vprp_3pm <- as.formula('log(vprp_3pm) ~ tmin + 0')
  opt$solarrad <- as.formula('solarrad ~ tmin + tmax + 0')
  opt$other <- 'DoY average'


  return(opt)
}
