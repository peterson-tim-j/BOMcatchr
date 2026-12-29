# Check infilling formula is acceptable and the required variables are being extracted.
.check_infill_options <- function(vars, frm_name, frm) {

  if (frm_name == 'other') {
    other.options = c('DoY average', 'monthly average', 'seasonal average')
    if (!is.character(frm) || length(frm)>1  || !(frm %in% other.options))
      .pretty_stop('infilling.options$other must be a single character string from the available options. Please check inputs.')

  } else if (frm_name == 'anomalies') {
    if (!is.list(frm) || length(names(frm))==0)
      .pretty_stop('infilling.options$anomalies must be a named list of character mathamatical expressions, such as "<= 60". Please check inputs.')

    # Remove anomalies checks for variables not being extracted.
    ind <- names(frm) %in% vars
    frm <- frm[ind]

  } else {
    # Check formula is an acceptable string option or a valid formula
    is.form = F
    if (is.character(frm)) {
      if (length(frm)>1)
        .pretty_stop('infilling.options$infill.solar must be a single character string. Please check inputs.')
      if (!(frm %in% frm)) {
        # Is input a valid formula?
        is.form =  tryCatch({
          frm <- as.formula(frm)
          inherits(frm, "formula")
        }, error = function(e) {
          FALSE
        })
        # If not a formula and not a valid item, throw error. Else check formula has valid terms
        if (!is.form)
          .pretty_stop(paste('The gap infill formula for', frm_name, 'must be a single character string for a formula (as a character string or formula). Please check inputs.'))
      }
    } else if (inherits(frm, "formula"))
      is.form <- T
    else
      .pretty_stop(paste('The gap infill formula for', frm_name, 'must be a formula or a single character. Please check inputs.'))

    if (is.form) {
      form_varnames <- all.vars(frm)
      form_varnames_RHS = form_varnames[2:length(form_varnames)]
      vars <- c(vars, 'months', 'quarters')
      if (!(form_varnames[1] %in% vars)) {
        frm <- NA
      } else if (!all( form_varnames_RHS %in% vars)) {
        ind <- !(form_varnames_RHS %in% vars)
        vars_missing <- form_varnames_RHS[ind]
        .pretty_stop(paste('The right side of the infill formula for', frm_name,
                         'includes the following variable(s) that are not extracted and not "months" or "quarters":',
                         paste(vars_missing, collapse = ', ')))
      }
    }
  }

  return(frm)
}

# Set anomalies to NA for latter infilling.
# Each variable listed in opt is evaluated. Each variable being
# evaluated can have multiple expressions for the data being valid.
.remove_anomalies <- function(data, time.points, opt) {
  for (ivar in names(opt)) {
    is_valid  <- matrix(T, nrow(data[[ivar]]), ncol(data[[ivar]]))
    for (iexpr in opt[[ivar]]) {

      tryCatch({
        eval_expr <- str2expression(paste0(ivar, iexpr))
        is_valid  <- is_valid & eval(eval_expr, envir = data)
      },
      error = function(e) {
        warning(paste('The anomaly checking for the variable', ivar,' failed and is being skipped.\n',
                      'The failing expression is:',iexpr),
                immediate. = T)
      }
      )
    }

    data[[ivar]][!is_valid] <- NA
  }
  return(data)
}

# Apply formula for infilling the gaps
.do_infilling = function(data, time.points, opt) {

  for (ivar in names(data)) {
    data_ivar <- data[[ivar]]
    time_ivar <- time.points[[ivar]]
    form_ivar <- opt[[ivar]]

    for (icol in 1:ncol(data_ivar)) {
      tryCatch({
        # Build DF for one column with all vars
        data_icol <- sapply(data, `[`, , icol)
        data_icol <- as.data.frame(data_icol)

        # Any NAs in var to infill?
        ind <- is.na(data_icol[[ivar]])

        # Predict NA gaps
        if (any(ind)) {
          # Add time interaction terms.
          data_icol <- cbind(data_icol,
                             months = factor(months(time_ivar)),
                             quarters = factor(quarters(time_ivar))
          )

          # Built and predict NAs
          mod <- lm(formula = form_ivar,
                    data = data_icol[!ind, ],
                    na.action = na.omit)

          pred_ivar <- predict.lm(mod,
                                  newdata = data_icol[ind, ],
                                  interval = 'none')

          data_ivar[ind, icol] <- pred_ivar
        }
      },
      error = function(e) {
        warning(paste('The infilling for the variable', ivar,' failed and is being skipped.\n',
                      'The failing expression is:',deparse1(form_ivar)),
                immediate. = T)
      }
      )
    }
    data[[ivar]] <- data_ivar
  }
  return(data)
}

# Infill using time averaging
.do_infilling_timeavg <- function(data, time.points, fn) {

  # Get number of grid cells to est
  npoints = ncol(data)

  extractYear = as.numeric(format(time.points,"%Y"))
  extractMonth = as.numeric(format(time.points,"%m"))
  extractDay = as.numeric(format(time.points,"%d"))

  # Calculate the average daily solar radiation for each day of the year.
  monthdayUnique = sort(unique(extractMonth*100+extractDay));
  day = as.integer(format(time.points, "%d"));
  month = as.integer(format(time.points, "%m"));
  monthdayAll = month*100+day;
  data_avg = matrix(NA, length(monthdayUnique), npoints);
  for (j in 1:length(monthdayUnique)) {
    ind = monthdayAll==monthdayUnique[j];
    if (sum(ind)==1) {
      data_avg[j,] = data[ind,];
    } else {
      if (npoints==1) {
        data_avg[j,] = mean(data[ind,],na.rm=T)
      } else {
        data_avg[j,] = apply(stats::na.omit(data[ind,]),2,fn)
      }
    }
  }

  # Assign the daily average solar radiation to each day where all obs are NA
  for (j in 1:length(time.points)) {
    if (all(is.na(data[j, ]))) {
      ind = which(monthdayUnique==monthdayAll[j])
      if (length(ind)==1)
        data[j,] = data_avg[ind,]
    }
  }

  return(data)
}
