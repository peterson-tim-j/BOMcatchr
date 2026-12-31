#' Build a netCDF file of climate data.
#'
#' \code{grid_build} builds one netCDF file containing Australian climate data.
#'
#' grid_build creates one netCDF file of daily climate data.
#'
#' @details
#' One netCDF file is created that contains (by default) daily precipitation, daily precipitation RMSE, minimum daily temperature, maximum daily temperature,
#' daily vapour pressure at 9am and 3pm, daily solar radiation data, daily precipitation RMSE and monthly precipitation. The default data spans from 1/1/1900 to yesterday
#' and requires ~50GB of hard-drive space (using default compression).
#'
#' To minimise the runtime in extracting data, the netCDF file should be stored locally and not on a network drive.
#'
#' The climate data is sourced from the  Bureau of Meteorology Australian Water Availability Project
#' (\url{http://www.bom.gov.au/jsp/awap/}.  For details see Jones et al. (2009).
#'
#' The output from this function is required for all data extraction functions within this package and must
#' be ran prior.
#'
#' The function can be used to a build netCDF file from scratch or to update an existing netCDF file previously
#' derived from this function..
#'
#' @param ncdfFilename is a file path (as string) and name to the netCDF file.
#' If only a file name is given, then the file is assumed to exist / be created in \code{getwd()}. The default file name and path is \code{file.path(getwd(),'BOMcatchr_data.nc')}.
#' @param updateFrom is a date string specifying the start date for the gridded data. If
#' \code{ncdfFilename} is specified and exist, then the netCDF grids will be
#'  updated with new data from \code{updateFrom}. To update the file from the end of the last day in the file
#'  set \code{updateFrom=NA}. The default is \code{"1900-1-1"}.
#' @param updateTo is a date string specifying the end date for the gridded data. If
#'  \code{ncdfFilename} is specified and exist, then the netCDF grids will be
#'  updated with new data to \code{updateFrom}. The default is two days ago as YYYY-MM-DD.
#' @param vars is a vector of variables names to build or update. The available variables are: daily daily maximum temperature, minimum temperature,
#' daily precipitation, daily precipitation root-mean-square-error (RMSE), monthly precipitation, daily 9am and 3pm vapour pressure grids and
#' daily solar radiation The input vector for these options are \code{c('tmax', 'tmin', 'precip', 'precip.RMSE', 'precip.monthly',
#' 'vprp_9am', 'vprp_3pm', 'solarrad')}. Any or all of the defaults are available. If \code{vars = ''} and the netCDF does not exist, then the default is
#' all available variables as provided by \code{rownames(grid_sources())}. However, if \code{vars = ''} and the netCDF file does exist, then default
#' is to use the variable names in the file.
#' @param keepFiles is a logical scalar to keep the downloaded gridded data files. The default is \code{FALSE}.
#' @param compressionLevel is the netCDF compression level between 1 (low) and 9 (high), and \code{NA} for no compression.
#' Note, data extraction runtime may slightly increase with the level of compression. The default is \code{5}.
#' @param vars.sourceData is a data.frame of variable unit, time step and source URLs. This input is provided in-case the default URLs need to be changed.
#' The default is \code{grid_sources()}
#' @param chunksizes netCDF chunk size expressed as the number of elements along each dimension (see \code{RNetCDF::var.def.nc} for details). Here the default
#' is \code{c(30, 30, 5)}, which vignette 1 shows speeds-up extract by 110 times compared to the NetCDF library default chunking strategy set by an input of \code{NULL}.
#'  Note, the \code{chunksizes} can only be set when a new variable is added to a file. Once the variable is created, \code{chunksizes} cannot be modified.
#'
#' @return
#' A list of data.frames, one for each time step size (i.e. daily or monthly), giving an error code for each time step and variable.
#' The codes are as follows:
#' \itemize{
#'  \item{ 1: Successfully downloaded timestep and added it to the netCDF file.}
#'  \item{ 0: No code recorded (default). This is likely because the timestep was prior to the start of the available BOM data.}
#'  \item{-1: Error downloading the grid data for the timestep.}
#'  \item{-2: Error importing the downloaded data into the netCDF file.}
#' }
#'
#' @seealso
#' \code{\link{grid_summary}} for summarising the built data.
#' \code{\link{grid_ages}} for summarising the dates the gridded data was created by the BoM and downloaded, and what needs updating.
#' \code{\link{extract_data}} for extracting data at points and polygons.
#' \code{\link{extract_nstations}} for extracting the number of weather stations used at each time point to create the grids.
#'
#' @references
#' David A. Jones, William Wang and Robert Fawcett, (2009), High-quality spatial climate data-sets for Australia,
#' Australian Meteorological and Oceanographic Journal, 58 , p233-248.
#'
#' @examples
#' # The example shows how to build the netCDF data cubes.
#' # For extra example see \url{https://github.com/peterson-tim-j/BOMcatchr/blob/master/README.md}
#' #---------------------------------------
#'
#' # Set dates for building netCDFs and extracting data from 15 to 5 days ago.
#' startDate = as.Date(Sys.Date()-15,"%Y-%m-%d")
#' endDate = as.Date(Sys.Date()-5,"%Y-%m-%d")
#'
#' # Set names for the netCDF file (in the system temp. directory).
#' ncdfFilename = tempfile(fileext='.nc')
#'
#' \donttest{
#' # Build netCDF grids for daily precipitation and only over the defined time period.
#' dataErr_df = grid_build(ncdfFilename=ncdfFilename,
#'              updateFrom=startDate,
#'              updateTo=endDate,
#'              vars = c('precip'))
#'
#' # Now, to demonstrate updating the netCDF grids to one day ago, rerun with
#' # the same file names but \code{updateFrom=NA}.
#' dataErr_df = grid_build(ncdfFilename=ncdfFilename,
#'              updateFrom=NA)
#'
#'  # Remove temp. file
#'  unlink(ncdfFilename)
#' }
#' @export
grid_build <- function(
  ncdfFilename=file.path(getwd(),'BOMcatchr_data.nc'),
  updateFrom = as.Date("1900-01-01","%Y-%m-%d"),
  updateTo  = as.Date(Sys.Date()-2,"%Y-%m-%d"),
  vars = '',
  keepFiles=FALSE,
  compressionLevel = 5,
  vars.sourceData = grid_sources(),
  chunksizes = c(30, 30, 5))  {

  # Get system time to estimate run time at the end.
  sys.start.time = Sys.time()

  # Check file name is a string
  if (!is.character(ncdfFilename))
    .pretty_stop('ncdfFilename is invalid. It must be a character string for the file name.')

  # Get working folder
  workingFolder = dirname(ncdfFilename)
  if (workingFolder == '.')
    workingFolder = getwd()

  # Check file and folder names and that they're writable
  if (file.exists(ncdfFilename)) {
    # check write access to existing netcdf file
    if (file.access(ncdfFilename, mode = 2) != 0)
      .pretty_stop('ncdfFilename cannot be written to. Check folder.')
  } else {
    # Get path for new netcdF file
    if (dirname(ncdfFilename) == '.') {
      if (file.access(workingFolder, mode=2) != 0)
        .pretty_stop('ncdfFilename cannot be written to the working directory. Check the working directory.')
    } else {
      if (file.access(dirname(ncdfFilename), mode=2) != 0)
        .pretty_stop('ncdfFilename cannot be written to the file directory. Check the fle name and path.')
    }
  }

  # Check the input vars list
  #----------------
  if (!is.character(vars))
    .pretty_stop('vars must be a character vector of variables names.')

  # If vars is empty, then set the defaults.
  if (length(vars)==1 && vars=='') {
    if (file.exists(ncdfFilename))
      vars = rownames(grid_summary(ncdfFilename))
    else
      vars = rownames(grid_sources())
  }

  # Check the input variables
  vars.all = grid_sources()
  vars.all.names = rownames(vars.all)
  if (length(vars)==0)
    .pretty_stop('The input data variable names,  vars, must be input.')
  if ( !all(unique(vars) %in% vars.all.names))
    .pretty_stop(paste('The input vars contain unhandled variable names. The available inputs vars are:',
               paste(vars.all.names, collapse = ', ')))

  # Set number of variables
  nvars = length(vars)

  # Check that the ncdf file exists.
  vars.prior = c()
  if (file.exists(ncdfFilename)) {
    # Get the list of existing variables.
    vars.prior.summary <- grid_summary(ncdfFilename)
    grid.prior = vars.prior.summary$group
    vars.prior = row.names(vars.prior.summary)

    # Check existing grid has some data in it, else stop
    if (all(vars.prior.summary$from == as.Date('0000-01-01')) &&
        all(vars.prior.summary$to == as.Date('9999-12-31')))
      .pretty_stop('The input netCDF file is empty. Delete file and rebuild new netCDF file.')

    # Get new variables to add to netCDF file
    ind.vars2add = !(vars %in% vars.prior)
    vars.2add = vars[ind.vars2add]

    # Set variables to update. Note this is all of
    # the existing variables in the netCDF file,
    # *(excludes those variable to add).
    # This is done because, if the updateFrom
    # or updateTo for vars extends beyond the
    # current data range, then all variables need
    # to be updated. Later, vars.2update is filtered
    # based on updateFrom and updateTo period.
    ind.vars2update = vars.prior
    vars.2update = vars.prior
  } else {
    vars.2update = c()
    vars.2add = vars
  }
  vars.2modify = c(vars.2add, vars.2update)
  nvars.2modify = length(vars.2modify)
  nvars.2update = length(vars.2update)
  nvars.2add = length(vars.2add)

  # Check the compression level is NA or an integer b/w 1 and 9
  if (is.numeric(compressionLevel)) {
    if (compressionLevel<1 || compressionLevel>9) {
      .pretty_stop('compressionLevel input must be NA or an integer between 1 and 9')
    }
  } else if (!is.na(compressionLevel))  {
    .pretty_stop('compressionLevel input must be NA or an integer between 1 and 9')
  }

  # Check input dates and convert and check input time dates
  #----------------
  if (is.na(updateFrom) || nchar(updateFrom)==0) {
    updateFrom = NA
  } else if (is.character(updateFrom)) {
    updateFrom = as.Date(updateFrom,'%Y-%m-%d')
    if (is.na(updateFrom))
      .pretty_stop('The input updateFrom appears to be an implausible date. Please check.')
  }
  if (is.na(updateTo) || nchar(updateTo)==0) {
    updateTo = as.Date(Sys.Date()-2,"%Y-%m-%d")
  } else if (is.character(updateTo)) {
    updateTo = as.Date(updateTo,'%Y-%m-%d')
    if (is.na(updateTo))
      .pretty_stop('The input updateTo appears to be an implausible date. Please check.')
  } else if (methods::is(updateTo,"Date")) {
    updateTo = min(c(as.Date(Sys.Date()-1,"%Y-%m-%d"),updateTo));
  }
  if (!is.na(updateFrom) && updateFrom >= updateTo)
    .pretty_stop('The update dates are invalid. updateFrom must be prior to updateTo')
  #----------------

  # Check chunksizes
  if ( !is.null(chunksizes) &&  !is.vector(chunksizes))
       .pretty_stop('The input chunksizes is invalid. It must be NULL or a vector of three integers greater than or equal to one.')
  if ( is.vector(chunksizes) && length(chunksizes) != 3)
       .pretty_stop('The input chunksizes is invalid. If inputting a vector it must be three integers greater than or equal to one.')
  if ( is.vector(chunksizes) && any(chunksizes<1))
    .pretty_stop('The input chunksizes is invalid. If inputting a vector it must be three integers greater than or equal to one.')

  # Increase maximum file download time from 60 sec to 300 sec.
  # This is following the request from Em. Prof. Brian Ripley on 9/12/2020.
  options(timeout = max(300, getOption("timeout")))

  # Test internet connection
  if (!curl::has_internet())
    .pretty_stop('No internet connection appears available. Check connection.')

  # Test downloading of required data and get grid geometry.
  filedate_str = '20000101'
  gridgeo = data.frame(nCols  = rep(NA,nvars), nRows = rep(NA,nvars),
                       SWLong = rep(NA,nvars), SWLat = rep(NA,nvars),
                       DPixel = rep(NA,nvars), nodata= rep(NA,nvars),
                       has.geom = rep(F,nvars),
                       ellipsoid.crs = rep(NA,nvars),
                       time.step = rep(NA,nvars),
                       time.datum = rep(NA,nvars),
                       row.names = vars)
  message('... Testing downloading of each variable time point 01/01/2010.')
  msg_suffix = 'Try another variable, check the URL input to vars.sourceData or visit the URL within a browser to confirm the file can be manually downloaded.'
  for (ivar in vars.2modify) {
    message(paste('    Testing',ivar,'grid data.'))
    tryCatch({
      destFile <- .grid_download(vars.all[ivar,]$data.URL,
                                 vars.all[ivar,]$data.file.extension,
                                 vars.all[ivar,]$data.file.format,
                                 vars.all[ivar,]$time.step,
                                 ivar,
                                 workingFolder,
                                 filedate_str)
      },
      error = function(e) {
        .pretty_stop(paste('File download failed.', msg_suffix))
      }
    )

    # Check downloaded file is likely to be as expected.
    if (destFile$didFail != 0)
      .pretty_stop(paste('File download was unsuccessful.', msg_suffix))
    if (!file.exists(destFile$file.name))
      .pretty_stop(paste('File download failed because the local file does not exist.', msg_suffix))
    if (file.size(destFile$file.name) <= 1E4)
      .pretty_stop(paste('File download failed because the downloaded file size is too small to be valid (is < 10KB).', msg_suffix))

    # Get the grid geometry
    tryCatch({
      headerData <- .grid_read(destFile$file.name,
                               vars.all[ivar,]$data.file.format,
                               only.header=T)
      gridgeo[ivar,]$nCols  <- headerData$nCols
      gridgeo[ivar,]$nRows  <- headerData$nRows
      gridgeo[ivar,]$SWLong <- headerData$SWLong
      gridgeo[ivar,]$SWLat  <- headerData$SWLat
      gridgeo[ivar,]$DPixel <- headerData$DPixel
      gridgeo[ivar,]$nodata <- headerData$nodata
      gridgeo[ivar,]$has.geom = TRUE;

      # Add ellipsoid CRS from grid_sources()
      gridgeo[ivar,]$ellipsoid.crs = vars.all[ivar,]$ellipsoid.crs

      # Add time step for variable
      gridgeo[ivar,]$time.step = vars.all[ivar,]$time.step

      # Add string for time origin
      gridgeo[ivar,]$time.datum = paste( gridgeo[ivar,]$time.step, "since 1900-01-01 00:00:00.0 -0:00")

      # Delete downloaded file.
      if (file.exists(destFile$file.name) && !keepFiles)
        file.remove(destFile$file.name)
    },
    error = function(e) {
      .pretty_stop('Reading in the data file failed. Try another variable, check the contents of the downloaded file or check the URL input to vars.sourceData.')
    }
    )
  }

  # Identify the unique grid dimensions and assign grid
  # to each variable name
  #-------------
  gridgeo.unique = unique.data.frame(gridgeo)
  ngrids = nrow(gridgeo.unique)
  vars.all = cbind(vars.all,ncdf.grid.name=NA)
  gridgeo.unique.newnames = rep('',ngrids)
  grid.max = 0
  # First get the existing grids
  for (ivar in vars.2update) {
    for (i in 1:ngrids) {
      if (all(gridgeo[ivar,] == gridgeo.unique[i,])
          && any(vars.prior %in% ivar)) {

          grd.tmp = vars.prior.summary[ivar,]$group
          #grd.tmp = sub("/.*", "", grd.tmp)
          vars.all[ivar,]$ncdf.grid.name = grd.tmp

          gridgeo.unique.newnames[i] = grd.tmp
          grid.max = max(grid.max,
                         as.numeric(sub(".*d", "", grd.tmp)))
      }
    }
  }
  # Add new grids, but ensure that and new grid geometry has a
  # different grid number and above that of the existing grids.
  for (ivar in vars.2add) {
    for (i in 1:ngrids) {
      if (all(gridgeo[ivar,] == gridgeo.unique[i,])
          && !any(vars.prior %in% ivar)) {

          # If there is NOT an existing name for this grid geometry, then
          # create a new name. Otherwise, add the existing name.
          if (gridgeo.unique.newnames[i] == '') {
            vars.all[ivar,]$ncdf.grid.name = paste('grid',i+grid.max,sep='')
            gridgeo.unique.newnames[i] = paste('grid',i+grid.max,sep='')
          } else {
            vars.all[ivar,]$ncdf.grid.name = gridgeo.unique.newnames[i]
          }
      }
    }
  }
  row.names(gridgeo.unique) = gridgeo.unique.newnames
  #-------------

  # Define each dimension for each unique grid
  timepoints = seq( as.Date("1900-01-01","%Y-%m-%d"), by="day", to=updateTo)
  grid.dims =vector('list',ngrids)
  names(grid.dims) = row.names(gridgeo.unique)
  for (i in 1:ngrids) {
    longVec = seq(gridgeo.unique[i,]$SWLong,
                     by = gridgeo.unique[i,]$DPixel,
                     length.out = gridgeo.unique[i,]$nCols)
    latVec = seq(gridgeo.unique[i,]$SWLat,
                    by = gridgeo.unique[i,]$DPixel,
                    length.out = gridgeo.unique[i,]$nRows)

    dxdy = gridgeo.unique[i,]$DPixel / 2
    ext = c( min(longVec) - dxdy,
             max(longVec) + dxdy,
             min(latVec)  - dxdy,
             max(latVec)  + dxdy
           )

    grid.dims[[i]] = list(long = longVec,
                          lat = latVec,
                          ext = ext,
                          time.datum = paste(gridgeo.unique$time.step[i], "since 1900-01-01 00:00:00.0 -0:00"),
                          crs = gridgeo.unique[i,]$ellipsoid.crs)
  }


  # Add new variables to netCDF
  if (nvars.2add>0) {

    # open or create netCDF file
    if (nvars.2update==0) {

      # Create of no updates, just new variables.
      ncout <- RNetCDF::create.nc(filename=ncdfFilename,
                                  format = 'netcdf4')

      # Add global attributes
      RNetCDF::att.put.nc(ncout,'NC_GLOBAL',
                          "title",
                          "NC_CHAR",
                          "BoM climate data")
      RNetCDF::att.put.nc(ncout,'NC_GLOBAL',
                          "institution",
                          "NC_CHAR",
                          "Data: BoM, R Code: Tim J. Peterson and Conrad Wasko")
      RNetCDF::att.put.nc(ncout,'NC_GLOBAL',
                          "history",
                          "NC_CHAR", paste("Created on", date()))

      # Get existing grid groups
      grid.prior = character()

    } else {
      ncout <- RNetCDF::open.nc(ncdfFilename, write=T)
    }

    # Add groups and dimensions for each grid geometry
    ind = which(!(names(grid.dims) %in% grid.prior))
    for (i in ind) {
      # Add new group
      grp = RNetCDF::grp.def.nc(ncout, names(grid.dims)[i])

      # Add ellipoid CRS to the grid
      RNetCDF::att.put.nc(grp,
                          variable = 'NC_GLOBAL',
                          name = "CRS",
                          type = "NC_CHAR",
                          value = grid.dims[[i]]$crs)

      # Add time dimension to group. Variable for dim also added
      # to allow attributes.
      RNetCDF::dim.def.nc(grp,
                          'Time',
                          unlim=TRUE)
      RNetCDF::var.def.nc(grp,
                          varname = 'Time',
                          vartype = 'NC_FLOAT',
                          dimensions = 'Time',
                          deflate = compressionLevel,
                          fletcher32 = T)
      RNetCDF::att.put.nc(grp,'Time',
                          "units",
                          "NC_CHAR",
                          grid.dims[[i]]$time.datum )

      # Define spatial dimensions
      vals= grid.dims[[i]]$long
      ndimvals = length(vals)
      RNetCDF::dim.def.nc(grp, 'Long',
                          dimlength = ndimvals,
                          unlim=FALSE)
      RNetCDF::var.def.nc(grp,
                          varname = 'Long',
                          vartype = 'NC_DOUBLE',
                          dimensions = 'Long',
                          deflate = compressionLevel,
                          fletcher32 = T)
      RNetCDF::att.put.nc(grp,'Long',
                          "units",
                          "NC_CHAR",
                          "degrees")
      RNetCDF::var.put.nc(grp,
                          'Long',
                          vals)

      vals= rev(grid.dims[[i]]$lat)
      ndimvals = length(vals)
      RNetCDF::dim.def.nc(grp, 'Lat',
                          dimlength = ndimvals,
                          unlim=FALSE)
      RNetCDF::var.def.nc(grp,
                          varname = 'Lat',
                          vartype = 'NC_DOUBLE',
                          dimensions = 'Lat',
                          deflate = compressionLevel,
                          fletcher32 = T)
      RNetCDF::att.put.nc(grp,'Lat',
                          "units",
                          "NC_CHAR",
                          "degrees")
      RNetCDF::var.put.nc(grp,
                          'Lat',
                          vals)

      # Add grid extend. Used by extract_layer()
      vals= grid.dims[[i]]$ext
      RNetCDF::att.put.nc(grp,
                          'NC_GLOBAL',
                          'ext',
                          "NC_DOUBLE",
                          vals)

      # Add attributes axis labels (for raster extraction)
      RNetCDF::att.put.nc(grp,
                          'Long',
                          "axis",
                          "NC_CHAR",
                          "X")
      RNetCDF::att.put.nc(grp,
                          'Lat',
                          "axis",
                          "NC_CHAR",
                          "Y")
      RNetCDF::att.put.nc(grp,
                          'Time',
                          "axis",
                          "NC_CHAR",
                          "T")
    }
    RNetCDF::close.nc(ncout)

    # Create netCDF variable definitions for each data type
    ncout <- RNetCDF::open.nc(ncdfFilename, write=T)
    fillvalue <- NA
    vardef.list = list()
    for (ivar in vars.2add) {

      # Get existing group ID
      ncdf.grid.name = vars.all[ivar,]$ncdf.grid.name
      grp = RNetCDF::grp.inq.nc(ncout, ncdf.grid.name)$self

      # Define variable in group
      RNetCDF::var.def.nc(ncfile = grp,
                          varname = ivar,
                          vartype = 'NC_FLOAT',
                          dimensions = c('Long', 'Lat', 'Time'),
                          chunking = T,
                          chunksizes = chunksizes,
                          deflate = compressionLevel,
                          fletcher32 = T)

      RNetCDF::var.def.nc(ncfile = grp,
                          varname = paste0(ivar,'.sourceDate'),
                          vartype = 'NC_UINT',
                          dimensions = c('Time'),
                          deflate = compressionLevel,
                          fletcher32 = T)

      RNetCDF::var.def.nc(ncfile = grp,
                          varname = paste0(ivar,'.createDate'),
                          vartype = 'NC_UINT',
                          dimensions = c('Time'),
                          deflate = compressionLevel,
                          fletcher32 = T)

      RNetCDF::var.def.nc(ncfile = grp,
                          varname = paste0(ivar,'.numStations'),
                          vartype = 'NC_INT',
                          dimensions = c('Time'),
                          deflate = compressionLevel,
                          fletcher32 = T)

      # Add variable attributes
      RNetCDF::att.put.nc(grp,
                          ivar,
                          'Start_date',
                          "NC_CHAR",
                          "0000-1-1")
      RNetCDF::att.put.nc(grp,
                          ivar,
                          'End_date',
                          "NC_CHAR",
                          "9999-12-31")
      RNetCDF::att.put.nc(grp,
                          ivar,
                          'time.step',
                          "NC_CHAR",
                          vars.all[ivar,]$time.step)
      RNetCDF::att.put.nc(grp,
                          ivar,
                          "units",
                          "NC_CHAR",
                          vars.all[ivar,]$units)
      RNetCDF::att.put.nc(grp,
                          ivar,
                          "longname",
                          "NC_CHAR",
                          vars.all[ivar,]$label)

      # Add attribute for missing value
      RNetCDF::att.put.nc(grp,
                          ivar,
                          "_FillValue",
                          "NC_FLOAT",
                          gridgeo[ivar,]$nodata)

    }
    RNetCDF::close.nc(ncout)
  }

  # Get the start and end dates for each variable to be updated
  vars.summary <- grid_summary(ncdfFilename)

  # Set update from to the end of the current data
  if (is.na(updateFrom))
    updateFrom = min(vars.summary$to)

  # Limit update dates to plausible range
  updateFrom = max(as.Date('1900-01-01','%Y-%m-%d'), updateFrom)
  updateTo = min(as.Date(Sys.Date(),'%Y-%m-%d'), updateTo)

  message('... Checking updateFrom and updateTo dates.')

  # Adjust updateTo to the end of current month, else end of last month.
  use.MonthlyData = F
  if ( any(vars.all[vars.2modify,]$time.step == 'months')) {
    use.MonthlyData = T
    if (updateTo != .get_end_of_month(updateTo) || .get_end_of_month(updateTo)  > Sys.Date() ) {
      updateTo = .get_end_of_month(updateTo)
      if (updateTo  > Sys.Date())
        updateTo = .get_end_of_last_month(updateTo)

      message('       - updateTo adjusted to the end of the month and less than today (given using monthly data).')
    }
  }


  # If the earliest and latest dates from existing data differ, then
  # change updateFrom and updateTo
  if (any(updateFrom > vars.summary[vars.2update,]$to)) {
    updateFrom = min(vars.summary[vars.2update,]$to)
    message('       - updateFrom reduced to ensure no time gaps for any variables.')
  }
  if (any(updateTo < vars.summary[vars.2update,]$from)) {
    updateTo = min(vars.summary[vars.2update,]$from)
    message('       - updateTo increased to ensure no time gaps for any variables.')
  }
  if (any(updateTo > vars.summary[vars.2update,]$to) &&
      any(updateTo < vars.summary[vars.2update,]$to) ) {
    updateTo = max(vars.summary[vars.2update,]$to)
    message('       - updateTo increased to ensure all variables have the same end date.')
  }
  if (any(updateFrom > vars.summary[vars.2update,]$to)) {
    updateFrom = min(vars.summary[vars.2update,]$to)
    message('       - updateFrom reduced to ensure no time gaps for any variables.')
  }

  # Check duration is sufficient for monthly data.
  if (use.MonthlyData) {
    # Check sufficient number of months for monthly data
    if (as.numeric(format(updateFrom, "%Y")) == as.numeric(format(updateTo, "%Y")) &&
        as.numeric(format(updateFrom, "%m")) == as.numeric(format(updateTo, "%m")) )
      .pretty_stop('The input updateFrom and updateTo must span more than one month when monthly time step date is being handled.')
  }

  # Filter vars.2update. If the input vars exists in the netCDF and the data range
  # is wholly within the existing data range, then only update this variable.
  # However, if the
  ind = rep(TRUE, length(vars.2update))
  names(ind) = vars.2update
  for (ivar in vars.2update) {
    if (updateFrom >= vars.summary[ivar,]$from  &&
        updateTo <= vars.summary[ivar,]$to &&
        !(any(ivar %in% vars)))
      ind[ivar] = F
  }
  vars.2update = vars.2update[ind]
  nvars.2update = length(vars.2update)

  # Update list of variables to modify in any way
  vars.2modify = c(vars.2add, vars.2update)
  nvars.2modify = length(vars.2modify)

  if (difftime(updateTo, updateFrom, units="days") <1)
      .pretty_stop('The update dates are less than 1 day. Check the inputs dates are as YYYY-MM-DD')

  # Give summary of data changes
  message('... NetCDF file will be updated as follows:')
  if (nvars.2add==0) {
    message('       - New variables to add: (none)')
  } else {
    message(paste(c('       - New variables to add: ',paste(vars.2add, ' '))))
  }
  if (nvars.2update==0) {
    message('       - Existing variables to modify: (none)')
  } else {
    message(paste(c('       - Existing variables to modify: ',paste(vars.2update, ' '))))
  }
  message(paste('       - Data will be updated from ',
                format.Date(updateFrom,'%Y-%m-%d'),' to ',
                format.Date(updateTo,'%Y-%m-%d')));

  # Build list of DFs recording success/errors per variable and time step
  buildSummary = list()
  has_errors = F
  for (ivar.timestep in unique(vars.all$time.step)) {
    buildSummary[[ ivar.timestep]] = data.frame(date = as.Date(numeric()),
                                               row.names	= NULL)
  }

  message('... Downloading data for each variable and importing to netcdf file:')
  ncout <- RNetCDF::open.nc(ncdfFilename, write=T)
  for (ivar in vars.2modify) {

    # Get group for current var
    ivar.grid = vars.summary[ivar,]$group
    igrp = RNetCDF::grp.inq.nc(ncout, grpname = ivar.grid)$self
    ivar.url = vars.all[ivar,]$data.URL
    ivar.url.ext = vars.all[ivar,]$data.file.extension
    ivar.file.ext = vars.all[ivar,]$data.file.format
    ivar.timestep = vars.all[ivar,]$time.step

    # Set time points to update for the time step of this variable
    timepoints2Update = .get_ncdf_dates(updateFrom, updateTo, ivar.timestep)
    ntimepoints2Update = length(timepoints2Update)

    # Initialise start and end dates denoting the first successful time point
    # imported to the netcDF.
    import.start_date = as.Date("9999-12-31",'%Y-%m-%d')
    import.end_date = as.Date("0000-1-1",'%Y-%m-%d')

    # Add date to output df
    if ( nrow(buildSummary[[ ivar.timestep ]]) ==0 )
      buildSummary[[ ivar.timestep ]][1:ntimepoints2Update,'date'] = timepoints2Update
    buildSummary[[ ivar.timestep ]][1:ntimepoints2Update, ivar] = rep(0, ntimepoints2Update)

    # Setup progress bar
    pbar <- progress::progress_bar$new(
      format = paste("    ",ivar,": :current of :total  [:bar] :percent in :elapsed",sep=''),
      total = ntimepoints2Update, clear = FALSE, width= 80)

    for (i in 1:ntimepoints2Update){

      # Update progress bar
      pbar$tick()

      # Get date string for input filenames
      datestring<-format(timepoints2Update[i], "%Y%m%d")

      # Download data
      destFile <- .grid_download(ivar.url,
                                ivar.url.ext,
                                ivar.file.ext,
                                ivar.timestep,
                                ivar,
                                workingFolder,
                                datestring)

      # Read in grid and add to netCDF file
      if (destFile$didFail == 0 && file.exists(destFile$file.name) && file.size(destFile$file.name) > 1E4) {
        var.failed <- tryCatch({
          # Read in downloaded grid, number stations and creation date
          grid.tmp <- .grid_read(destFile$file.name,
                                ivar.file.ext,
                                only.header=F,
                                gridgeo[ivar,]$nRows,
                                gridgeo[ivar,]$nCols,
                                noData=gridgeo[ivar,]$nodata)

          # Find index to the date to update within the net CDF grid
          ind = .get_ncdf_date_index(gridgeo[ivar,]$time.datum,
                                     timepoints2Update[i])

          # Put new grid in netCDF
          RNetCDF::var.put.nc(igrp,
                              ivar,
                              t(grid.tmp$grd),
                              start=c(1, 1, ind),
                              count = c(gridgeo[ivar,]$nCols, gridgeo[ivar,]$nRows, 1),
                              na.mode=1)

          # Put the number of stations into the netCDF
          RNetCDF::var.put.nc(igrp,
                              paste0(ivar,'.numStations'),
                              grid.tmp$n_stations,
                              start=ind,
                              count = 1,
                              na.mode=1)

          # Record the source date of the data added to the ncdf
          RNetCDF::var.put.nc(igrp,
                              paste0(ivar,'.sourceDate'),
                              as.integer(format(Sys.Date(), "%Y%m%d")),
                              start=ind,
                              count = 1,
                              na.mode=1)

          # Record the grid creation date of the data added to the ncdf
          RNetCDF::var.put.nc(igrp,
                              paste0(ivar,'.createDate'),
                              as.integer(format(grid.tmp$createDate, "%Y%m%d")),
                              start=ind,
                              count = 1,
                              na.mode=1)

          # Update successful dates imported.
          if (import.start_date > timepoints2Update[i])
            import.start_date <- timepoints2Update[i]
          if (import.end_date < timepoints2Update[i])
            import.end_date <- timepoints2Update[i]

          # Return  no error
          FALSE
        },error = function(cond) {
          # Return error
          TRUE
        })

        # Handle recording of errors.
        if (var.failed == T) {
          buildSummary[[ ivar.timestep ]][i, ivar] = -2
          has_errors = T
        } else
          buildSummary[[ ivar.timestep ]][i, ivar] = 1

      } else {
        buildSummary[[ ivar.timestep ]][i, ivar] = -1
        has_errors = T
      }

      # Delete downloaded file.
      if (file.exists(destFile$file.name) && !keepFiles)
        file.remove(destFile$file.name)
    }

    # Syncing variable data to netCDF file
    RNetCDF::sync.nc(ncout)

    # Get existing netCDF start and end dates
    ncdf.start_date =  RNetCDF::att.get.nc(igrp, ivar, 'Start_date')
    ncdf.end_date =  RNetCDF::att.get.nc(igrp, ivar, 'End_date')
    ncdf.start_date = as.Date(ncdf.start_date, '%Y-%m-%d')
    ncdf.end_date = as.Date(ncdf.end_date, '%Y-%m-%d')

    # Update start and end dates of the available data
    if ( ncdf.start_date == as.Date("0000-1-1",'%Y-%m-%d') || import.start_date < ncdf.start_date) {

      # If monthly, shift to the start of the month
      if (ivar.timestep == 'months')
        import.start_date = as.Date(format( as.Date(import.start_date,'%Y-%m-%d'),"%Y-%m-01"))

      RNetCDF::att.put.nc(igrp,
                          ivar,
                          'Start_date',
                          "NC_CHAR",
                          format.Date(import.start_date,'%Y-%m-%d') )
    }

    if ( ncdf.end_date == as.Date("9999-12-31",'%Y-%m-%d') || import.end_date > ncdf.end_date)
      RNetCDF::att.put.nc(igrp,
                          ivar,
                          'End_date',
                          "NC_CHAR",
                          format.Date(import.end_date,'%Y-%m-%d'))
  }

  # Close the file, writing data to disk
  RNetCDF::close.nc(ncout)

  # Remove empty list items form returned status
  ind = unlist(lapply(buildSummary, 'nrow'))>0
  buildSummary = buildSummary[ind]

  message('Data file construction FINISHED.')
  if (has_errors) {
    message('WARNING: Errors were encountered downloading and/or importing the data.')
    message('         Check the output list variable for details of the errors.')
  } else
    message('Zero errors were encountered downloading and/or importing the data.')

  duration <- difftime(Sys.time(), sys.start.time, units="secs")
  x <- abs(as.numeric(duration))
  message(sprintf("Total run time (DD:HH:MM:SS): %02d:%02d:%02d:%02d",
            x %/% 86400,  x %% 86400 %/%
            3600, x %% 3600 %/% 60,  x %% 60 %/% 1))

  return(buildSummary)

}
