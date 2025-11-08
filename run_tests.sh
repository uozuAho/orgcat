#!/bin/bash
set -e

pushd src/orgcat.domain.test
dotnet test
popd
pushd src/orgcat.web.test
./reset_test_db.sh
dotnet test
docker stop orgcat_pg_test
popd
